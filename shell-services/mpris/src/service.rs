//! Every player on the session bus, followed by signal alone.
//!
//! Three subscriptions and no timer: `NameOwnerChanged` under the MPRIS namespace for
//! players arriving and leaving, `PropertiesChanged` on `/org/mpris/MediaPlayer2` for
//! everything a player says about itself, and `Seeked` for the one thing
//! `PropertiesChanged` is not allowed to carry.

use std::sync::Arc;
use std::time::{Duration, Instant};

use futures_util::stream::{BoxStream, SelectAll, StreamExt};
use koompi_service::{drain, Backoff, Error, Result, Service};
use tokio::sync::{watch, Mutex};
use tokio::task::JoinHandle;
use zbus::fdo::{DBusProxy, PropertiesProxy};
use zbus::message::Message;
use zbus::names::InterfaceName;
use zbus::proxy::CacheProperties;
use zbus::{Connection, MatchRule, MessageStream};

use crate::metadata::Props;
use crate::player::{props, Player, PositionCursor};
use crate::priority::{choose, shadow_of, ChoiceReason};
use crate::proxy::{PATH, PLAYER_IFACE, PREFIX, ROOT_IFACE};

const ROOT: InterfaceName<'static> = InterfaceName::from_static_str_unchecked(ROOT_IFACE);
const PLAYER: InterfaceName<'static> = InterfaceName::from_static_str_unchecked(PLAYER_IFACE);

#[derive(Debug, Clone, PartialEq)]
pub struct MprisState {
    pub players: Vec<Player>,
    /// The bus name of the chosen player, if there is one.
    pub active: Option<String>,
    pub reason: ChoiceReason,
}

pub struct MprisService {
    ctx: Arc<Ctx>,
    rx: watch::Receiver<MprisState>,
    task: JoinHandle<()>,
}

impl Service for MprisService {
    type State = MprisState;

    fn state(&self) -> MprisState {
        self.rx.borrow().clone()
    }

    fn subscribe(&self) -> watch::Receiver<MprisState> {
        self.rx.clone()
    }
}

impl Drop for MprisService {
    fn drop(&mut self) {
        self.task.abort();
    }
}

impl MprisService {
    pub async fn connect() -> Result<Self> {
        Self::with_connection(Connection::session().await?).await
    }

    pub async fn with_connection(conn: Connection) -> Result<Self> {
        let ctx = Arc::new(Ctx {
            conn,
            pinned: Mutex::new(None),
        });

        // Before the first read, not inside the task that drains it. A match rule added
        // later does not backfill, and half of what this crate reports happens exactly
        // once: a `Seeked`, or a player taking or dropping its name. Subscribing after
        // the read would lose whichever of those landed in the gap, and nothing repeats
        // them. Reading after subscribing can instead replay a change we already have,
        // which merges to the same state.
        let wake = wake_stream(&ctx).await?;

        let mut players = Registry::default();
        for bus_name in list_players(&ctx).await? {
            players.add(read_player(&ctx, &bus_name).await.ok());
        }
        players.reshadow();

        let (tx, rx) = watch::channel(players.state(None));
        let task = tokio::spawn(run(Arc::clone(&ctx), tx, players, wake));

        Ok(Self { ctx, rx, task })
    }

    /// The pin holds only while the player is still a candidate; the rule takes back over
    /// the moment it leaves.
    pub async fn pin(&self, bus_name: Option<&str>) {
        *self.ctx.pinned.lock().await = bus_name.map(ToOwned::to_owned);
    }
}

struct Ctx {
    conn: Connection,
    pinned: Mutex<Option<String>>,
}

/// The players, their cached property maps, and the one decode path they all go through.
///
/// `Position` never enters a cache: it is the property the spec exempts from
/// `PropertiesChanged`, so a stored copy is stale by definition. It lives in the cursor.
#[derive(Default)]
struct Registry {
    entries: Vec<Entry>,
}

struct Entry {
    root: Props,
    player_props: Props,
    player: Player,
}

impl Registry {
    fn add(&mut self, entry: Option<Entry>) {
        if let Some(entry) = entry {
            self.remove(&entry.player.bus_name);
            self.entries.push(entry);
        }
    }

    fn remove(&mut self, bus_name: &str) {
        self.entries.retain(|e| e.player.bus_name != bus_name);
    }

    fn by_owner(&mut self, owner: &str) -> Option<&mut Entry> {
        self.entries.iter_mut().find(|e| e.player.owner == owner)
    }

    /// A browser bus becomes a shadow the moment plasma-browser-integration appears and
    /// stops being one when it leaves, so this is recomputed over the whole set rather
    /// than decided once per player.
    fn reshadow(&mut self) {
        let names: Vec<String> = self.entries.iter().map(|e| e.player.bus_name.clone()).collect();
        for entry in &mut self.entries {
            entry.player.shadowed = shadow_of(&entry.player.bus_name, &names);
        }
    }

    fn state(&self, pinned: Option<&str>) -> MprisState {
        let players: Vec<Player> = self.entries.iter().map(|e| e.player.clone()).collect();
        let (index, reason) = choose(&players, pinned);
        MprisState {
            active: index.map(|i| players[i].bus_name.clone()),
            reason,
            players,
        }
    }
}

async fn list_players(ctx: &Ctx) -> Result<Vec<String>> {
    let names = DBusProxy::new(&ctx.conn)
        .await?
        .list_names()
        .await
        .map_err(|error| Error::Bus(error.into()))?;

    Ok(names
        .into_iter()
        .map(|name| name.to_string())
        .filter(|name| name.starts_with(PREFIX))
        .collect())
}

async fn properties<'a>(ctx: &'a Ctx, bus_name: &str) -> Result<PropertiesProxy<'a>> {
    Ok(PropertiesProxy::builder(&ctx.conn)
        .destination(bus_name.to_owned())?
        .path(PATH)?
        .cache_properties(CacheProperties::No)
        .build()
        .await?)
}

async fn read_player(ctx: &Ctx, bus_name: &str) -> Result<Entry> {
    let props = properties(ctx, bus_name).await?;
    let root = props.get_all(ROOT).await.unwrap_or_default();
    let mut player_props = props
        .get_all(PLAYER)
        .await
        .map_err(|error| Error::Bus(error.into()))?;

    if player_props.is_empty() {
        return Err(Error::Protocol(format!(
            "{bus_name} exports no {PLAYER_IFACE} properties"
        )));
    }

    let owner = owner_of(ctx, bus_name).await;
    let player = Player::from_props(bus_name.to_owned(), owner, &root, &player_props, None);
    player_props.remove("Position");

    Ok(Entry {
        root,
        player_props,
        player,
    })
}

/// A player claims its well-known name before it exports the object behind it; Chromium
/// reliably does. This is the crate's only wait, and it ends as soon as the object is
/// there rather than running on a schedule.
async fn read_player_when_ready(ctx: &Ctx, bus_name: &str) -> Option<Entry> {
    let mut backoff = Backoff::new(Duration::from_millis(120), Duration::from_millis(500));
    for attempt in 0..4 {
        match read_player(ctx, bus_name).await {
            Ok(entry) => return Some(entry),
            Err(_) if attempt < 3 => backoff.wait().await,
            Err(_) => return None,
        }
    }
    None
}

/// Signals carry the unique name, and a player is discovered under its well-known one.
async fn owner_of(ctx: &Ctx, bus_name: &str) -> String {
    let Ok(proxy) = DBusProxy::new(&ctx.conn).await else {
        return bus_name.to_owned();
    };
    match zbus::names::BusName::try_from(bus_name) {
        Ok(name) => proxy
            .get_name_owner(name)
            .await
            .map(|owner| owner.to_string())
            .unwrap_or_else(|_| bus_name.to_owned()),
        Err(_) => bus_name.to_owned(),
    }
}

async fn read_position(ctx: &Ctx, bus_name: &str) -> Option<i64> {
    let value = properties(ctx, bus_name)
        .await
        .ok()?
        .get(PLAYER, "Position")
        .await
        .ok()?;
    props::number(&value)
}

enum Wake {
    /// A well-known MPRIS name changed hands: `(name, new owner)`.
    Owner(String, String),
    /// `(sender, interface, changed, invalidated)`.
    Properties(String, String, Props, Vec<String>),
    /// `(sender, position)`.
    Seeked(String, i64),
}

/// Takes the wake stream rather than opening one, so the subscription cannot drift back
/// to after the first read: by the time this runs, every rule is already installed and
/// anything that arrived in the meantime is queued in front of it.
async fn run(
    ctx: Arc<Ctx>,
    tx: watch::Sender<MprisState>,
    mut registry: Registry,
    mut wake: SelectAll<BoxStream<'static, Wake>>,
) {
    while let Some(wake) = wake.next().await {
        match wake {
            Wake::Owner(bus_name, owner) => {
                if owner.is_empty() {
                    registry.remove(&bus_name);
                } else {
                    registry.add(read_player_when_ready(&ctx, &bus_name).await);
                }
                registry.reshadow();
            }
            Wake::Properties(sender, interface, changed, invalidated) => {
                apply_properties(&ctx, &mut registry, &sender, &interface, changed, invalidated).await;
            }
            Wake::Seeked(sender, position_us) => {
                let Some(entry) = registry.by_owner(&sender) else {
                    continue;
                };
                entry.player.position = PositionCursor::new(
                    position_us.max(0),
                    entry.player.rate,
                    entry.player.is_playing(),
                );
                entry.player.last_active = Instant::now();
            }
        }
        publish(&ctx, &tx, &registry).await;
    }
}

/// Merge what the player said into its cached maps and rebuild it from the one decode
/// path, rather than hand-patching a field per property name.
async fn apply_properties(
    ctx: &Ctx,
    registry: &mut Registry,
    sender: &str,
    interface: &str,
    changed: Props,
    invalidated: Vec<String>,
) {
    let Some(entry) = registry.by_owner(sender) else {
        return;
    };

    let cache = match interface {
        ROOT_IFACE => &mut entry.root,
        PLAYER_IFACE => &mut entry.player_props,
        _ => return,
    };
    // `Position` is never cached; if a player sends it anyway it is an anchor, not state.
    let announced_position = changed.get("Position").and_then(|value| props::number(value));
    for (key, value) in changed {
        if key == "Position" {
            continue;
        }
        cache.insert(key, value);
    }
    for key in &invalidated {
        cache.remove(key);
    }

    let before = entry.player.clone();
    let mut player = Player::from_props(
        before.bus_name.clone(),
        before.owner.clone(),
        &entry.root,
        &entry.player_props,
        before.shadowed,
    );

    let status_changed = player.playback_status != before.playback_status;
    let track_changed = crate::metadata::track_moved(&before.metadata, &player.metadata);
    let rate_changed = player.rate != before.rate;

    // The anchor is re-read exactly when something invalidated it: a status change, a rate
    // change or a new track. In between, interpolation is exact.
    let invalidated = status_changed || track_changed || rate_changed;
    let fresh = match announced_position {
        Some(position) => Some(position),
        None if invalidated => read_position(ctx, &before.bus_name).await,
        None => None,
    };

    player.position = next_cursor(
        before.position,
        fresh,
        invalidated,
        player.rate,
        player.is_playing(),
    );
    player.last_active = if status_changed || track_changed {
        Instant::now()
    } else {
        before.last_active
    };

    let Some(entry) = registry.by_owner(sender) else {
        return;
    };
    entry.player = player;
}

/// The anchor after a property change.
///
/// A change that touched nothing playback moves on leaves it exactly as it was: re-timing
/// an anchor that is still true would wake every subscriber and round the position again
/// for no reason. A player that will not answer `Position` still has to stop moving when
/// it pauses, so the interpolated value is frozen in place rather than left advancing.
fn next_cursor(
    old: PositionCursor,
    read: Option<i64>,
    invalidated: bool,
    rate: f64,
    advancing: bool,
) -> PositionCursor {
    if read.is_none() && !invalidated {
        return old;
    }
    let position = read.unwrap_or_else(|| old.at(Instant::now()));
    PositionCursor::new(position.max(0), rate, advancing)
}

async fn publish(ctx: &Ctx, tx: &watch::Sender<MprisState>, registry: &Registry) {
    let pinned = ctx.pinned.lock().await.clone();
    let state = registry.state(pinned.as_deref());
    tx.send_if_modified(|current| {
        let changed = *current != state;
        if changed {
            *current = state;
        }
        changed
    });
}

/// Three rules, none of them per player: a player that appears after start needs nothing
/// added and nothing removed when it goes.
async fn wake_stream(ctx: &Ctx) -> Result<SelectAll<BoxStream<'static, Wake>>> {
    let owners = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface("org.freedesktop.DBus")?
        .member("NameOwnerChanged")?
        .arg0ns("org.mpris.MediaPlayer2")?
        .build();

    // Both MPRIS interfaces live on the one path, so one rule covers Identity as well as
    // PlaybackStatus.
    let props = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface("org.freedesktop.DBus.Properties")?
        .member("PropertiesChanged")?
        .path(PATH)?
        .build();

    let seeked = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface(PLAYER)?
        .member("Seeked")?
        .build();

    let sender_of = |message: &Message| {
        message
            .header()
            .sender()
            .map(|sender| sender.to_string())
            .unwrap_or_default()
    };

    let streams: Vec<BoxStream<'static, Wake>> = vec![
        stream(&ctx.conn, owners, |message| {
            let (name, _old, new): (String, String, String) = message.body().deserialize().ok()?;
            name.starts_with(PREFIX).then_some(Wake::Owner(name, new))
        })
        .await?,
        stream(&ctx.conn, props, move |message| {
            let sender = sender_of(&message);
            let (interface, changed, invalidated): (String, Props, Vec<String>) =
                message.body().deserialize().ok()?;
            Some(Wake::Properties(sender, interface, changed, invalidated))
        })
        .await?,
        stream(&ctx.conn, seeked, move |message| {
            let sender = sender_of(&message);
            let position: i64 = message.body().deserialize().ok()?;
            Some(Wake::Seeked(sender, position))
        })
        .await?,
    ];

    Ok(futures_util::stream::select_all(streams))
}

/// Drained on a task of its own. `run` awaits the player on this same connection for
/// every property it reads back, and a player that starts a track emits a burst of
/// `PropertiesChanged`: see [`koompi_service::drain`].
async fn stream<T, F>(
    conn: &Connection,
    rule: MatchRule<'static>,
    classify: F,
) -> Result<BoxStream<'static, T>>
where
    T: Send + 'static,
    F: FnMut(Message) -> Option<T> + Send + 'static,
{
    let stream = MessageStream::for_match_rule(rule, conn, Some(32)).await?;
    Ok(drain(stream, classify).boxed())
}

#[cfg(test)]
mod tests {
    use super::*;

    /// `run` awaits the player for every property it reads back, on the connection the
    /// wake stream is on. A player starting a track emits `PropertiesChanged` per key,
    /// and a few players at once clear 32 without trying. The wedge is silent: the read
    /// never returns, so the state stops moving and nothing retries.
    #[tokio::test]
    async fn a_burst_from_a_player_does_not_wedge_the_read_the_loop_is_waiting_on() {
        let (them, ours) = koompi_service::testing::peers().await;
        let ctx = Ctx {
            conn: ours.clone(),
            pinned: Mutex::new(None),
        };
        let mut wake = wake_stream(&ctx).await.unwrap();

        let peer = tokio::spawn(async move {
            let peer = koompi_service::testing::listen(them).await;
            let changed = Props::new();
            let invalidated: Vec<String> = Vec::new();
            for _ in 0..512 {
                peer.conn()
                    .emit_signal(
                        None::<()>,
                        PATH,
                        "org.freedesktop.DBus.Properties",
                        "PropertiesChanged",
                        &(PLAYER_IFACE, &changed, &invalidated),
                    )
                    .await
                    .unwrap();
            }
            peer.answer_one_call().await;
        });

        // the loop is inside `read_player` here, not touching its wake stream
        koompi_service::testing::ping(&ours).await;
        peer.await.unwrap();

        let mut woken = 0;
        while let Some(wake) = wake.next().await {
            assert!(matches!(wake, Wake::Properties(..)));
            woken += 1;
            if woken == 512 {
                break;
            }
        }
        assert_eq!(woken, 512, "the burst was dropped, not drained");
    }

    #[test]
    fn a_pause_freezes_the_interpolated_position_even_when_the_player_will_not_answer() {
        let playing = PositionCursor::new(10_000_000, 1.0, true);
        let at_pause = playing.at(Instant::now());

        let paused = next_cursor(playing, None, true, 1.0, false);

        assert!(!paused.advancing);
        assert!((paused.position_us - at_pause).abs() < 50_000);
        // And it stays there: no clock moves a paused cursor.
        assert_eq!(
            paused.at(paused.read_at + Duration::from_secs(30)),
            paused.position_us
        );
    }

    #[test]
    fn a_player_that_answers_position_wins_over_the_interpolation() {
        let drifted = PositionCursor::new(10_000_000, 1.0, true);
        let anchored = next_cursor(drifted, Some(3_000_000), true, 1.0, true);

        assert_eq!(anchored.position_us, 3_000_000);
        assert!(anchored.advancing);
    }

    /// Chromium announces a volume change several times a second on some pages. None of
    /// those touch playback, so none of them may move the anchor or wake a subscriber.
    #[test]
    fn a_property_change_that_touches_nothing_leaves_the_anchor_exactly_as_it_was() {
        let playing = PositionCursor::new(10_000_000, 1.0, true);
        let after = next_cursor(playing, None, false, 1.0, true);

        assert_eq!(after, playing);
        assert_eq!(after.read_at, playing.read_at);
    }

    #[test]
    fn a_negative_position_is_clamped_rather_than_carried() {
        let cursor = next_cursor(PositionCursor::new(0, 1.0, false), Some(-42), true, 1.0, false);
        assert_eq!(cursor.position_us, 0);
    }
}
