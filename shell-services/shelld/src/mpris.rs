//! `mpris`: the crate's players, and the transport calls it already makes.
//!
//! The crate publishes only when a player says something, and nothing here runs on a
//! clock either. A watch of this daemon's own sits between the crate's and the actor for
//! two reasons: an anchor's wall-clock time is taken once and kept with it (see
//! [`crate::mpris_wire`]), and the answer to a `read_position` has to reach the consumer
//! as a `state`, which the crate has no way to publish.
//!
//! `lyrics` follows the same view, so both services share one [`Bus`]: one session bus
//! connection and one set of anchors, made by whichever of the two is subscribed first.

use std::sync::{Arc, Weak};
use std::time::SystemTime;

use koompi_mpris::{MprisConfig, MprisService, MprisState, PositionCursor};
use koompi_service::{PollRate, Service};
use serde_json::Value;
use tokio::sync::{watch, Mutex};

use crate::actor::Managed;
use crate::mpris_wire::{self, View};
use crate::proto::{ErrorCode, Failure, Outcome, Request};

/// Every command names its `player` by bus name, so the player is read once here.
pub struct MprisCmd {
    player: String,
    call: Call,
}

enum Call {
    ReadPosition,
    PlayPause,
    Next,
    Previous,
    Seek { offset_us: i64 },
    SetPosition { track_id: String, position_us: i64 },
}

impl MprisCmd {
    pub fn parse(request: &Request) -> Result<Self, Failure> {
        let call = match request.cmd.as_str() {
            "read_position" => Call::ReadPosition,
            "play_pause" => Call::PlayPause,
            "next" => Call::Next,
            "previous" => Call::Previous,
            "seek" => Call::Seek {
                offset_us: request.i64("offset_us")?,
            },
            "set_position" => Call::SetPosition {
                track_id: object_path(request.str("track_id")?)?,
                position_us: match request.i64("position_us")? {
                    position if position >= 0 => position,
                    _ => return Err(Failure::new(ErrorCode::BadRequest, "position_us < 0")),
                },
            },
            other => return Err(Failure::new(ErrorCode::UnknownCommand, other)),
        };
        Ok(Self {
            player: request.str("player")?.to_owned(),
            call,
        })
    }
}

/// `SetPosition` takes an `o`. Chromium sends its track ids as strings and one of them is
/// not a path at all, and such a track can only be moved with `seek`.
fn object_path(track_id: &str) -> Result<String, Failure> {
    let element = |part: &str| {
        !part.is_empty() && part.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_')
    };
    let valid = track_id == "/"
        || track_id
            .strip_prefix('/')
            .is_some_and(|rest| rest.split('/').all(element));
    if valid {
        Ok(track_id.to_owned())
    } else {
        Err(Failure::new(
            ErrorCode::BadRequest,
            format!("{track_id} is not an object path"),
        ))
    }
}

/// The players and the view of them that `mpris` and `lyrics` both follow. It goes when
/// the last service holding it is unsubscribed.
pub struct Bus {
    service: MprisService,
    view: watch::Sender<View>,
}

static SHARED: Mutex<Weak<Bus>> = Mutex::const_new(Weak::new());

/// The live [`Bus`], connecting one when there is none or the last one lost the session
/// bus. The poll rate is the one the first subscriber passed.
pub async fn shared(rate: PollRate) -> koompi_service::Result<Arc<Bus>> {
    let mut slot = SHARED.lock().await;
    if let Some(bus) = slot.upgrade().filter(|bus| !bus.view.borrow().lost) {
        return Ok(bus);
    }

    let service = MprisService::connect(MprisConfig { poll_rate: rate }).await?;
    let mut players = service.subscribe();
    let mut view = View::default();
    view.follow(&players.borrow_and_update());

    let (view, _) = watch::channel(view);
    tokio::spawn(forward(players, view.clone()));
    let bus = Arc::new(Bus { service, view });
    *slot = Arc::downgrade(&bus);
    Ok(bus)
}

impl Bus {
    pub fn watch(&self) -> watch::Receiver<View> {
        self.view.subscribe()
    }
}

pub struct Mpris {
    bus: Arc<Bus>,
}

impl Managed for Mpris {
    type State = View;
    type Cmd = MprisCmd;

    const NAME: &'static str = "mpris";

    async fn connect(rate: PollRate) -> koompi_service::Result<Self> {
        Ok(Self {
            bus: shared(rate).await?,
        })
    }

    fn watch(&self) -> watch::Receiver<View> {
        self.bus.watch()
    }

    fn encode(view: &View) -> Value {
        mpris_wire::encode(view)
    }

    fn fault(view: &View) -> Option<String> {
        view.lost.then(|| "the session bus closed".to_owned())
    }

    // No `set_poll_rate`: the crate's one wait, on a player that took its name before it
    // exported its object, takes the rate at connect and keeps it.

    async fn apply(self: Arc<Self>, cmd: MprisCmd) -> Outcome {
        let MprisCmd { player, call } = cmd;
        let source = self
            .bus
            .view
            .borrow()
            .player(&player)
            .map(|known| known.anchor.source)
            .ok_or_else(|| Failure::new(ErrorCode::BadRequest, format!("no player {player}")))?;

        let service = &self.bus.service;
        let done = match call {
            Call::ReadPosition => return self.read_position(&player, source).await,
            Call::PlayPause => service.play_pause(&player).await,
            Call::Next => service.next(&player).await,
            Call::Previous => service.previous(&player).await,
            Call::Seek { offset_us } => service.seek(&player, offset_us).await,
            Call::SetPosition {
                track_id,
                position_us,
            } => service.set_position(&player, &track_id, position_us).await,
        };
        done.map_err(refused)
    }
}

impl Mpris {
    /// One `Get`. The answer lands as that player's anchor, and so as the next `state`.
    async fn read_position(&self, player: &str, source: PositionCursor) -> Outcome {
        let position_us = self
            .bus
            .service
            .read_position(player)
            .await
            .map_err(refused)?;
        let at = SystemTime::now();
        self.bus
            .view
            .send_if_modified(|view| view.reanchor(player, source, position_us, at));
        Ok(())
    }
}

/// The player is on the bus and in the last state, so a call that fails is the player's
/// refusal. The crate calls a player that will not answer `Position` unavailable, which
/// here would read as the whole service being down.
fn refused(error: koompi_service::Error) -> Failure {
    Failure::new(ErrorCode::Rejected, error.to_string())
}

/// Ends when the crate's task does, which is how losing the session bus reaches the actor.
async fn forward(mut players: watch::Receiver<MprisState>, view: watch::Sender<View>) {
    while players.changed().await.is_ok() {
        let state = players.borrow_and_update().clone();
        view.send_if_modified(|view| view.follow(&state));
    }
    view.send_modify(|view| view.lost = true);
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse(line: &str) -> Result<MprisCmd, Failure> {
        MprisCmd::parse(&Request::parse(line).unwrap().unwrap())
    }

    fn refused<T>(parsed: Result<T, Failure>) -> ErrorCode {
        let Err(failure) = parsed else {
            panic!("expected a refusal");
        };
        failure.code
    }

    #[test]
    fn a_seek_without_a_player_is_bad_request() {
        let parsed = parse(r#"{"cmd":"seek","offset_us":5000000}"#);
        assert_eq!(refused(parsed), ErrorCode::BadRequest);
    }

    #[test]
    fn a_command_meant_for_another_service_is_unknown_here() {
        let parsed = parse(r#"{"cmd":"set_brightness","panel":"x","value":0.5}"#);
        assert_eq!(refused(parsed), ErrorCode::UnknownCommand);
    }

    #[test]
    fn a_seek_may_go_back() {
        let parsed =
            parse(r#"{"cmd":"seek","player":"org.mpris.MediaPlayer2.a","offset_us":-5000000}"#);
        assert!(matches!(
            parsed,
            Ok(MprisCmd {
                call: Call::Seek {
                    offset_us: -5_000_000
                },
                ..
            })
        ));
    }

    #[test]
    fn set_position_wants_a_track_path_and_a_position_inside_the_track() {
        let line = |track: &str, position: i64| {
            format!(
                r#"{{"cmd":"set_position","player":"org.mpris.MediaPlayer2.a","track_id":"{track}","position_us":{position}}}"#
            )
        };
        assert!(parse(&line("/org/mpris/MediaPlayer2/Track/1", 0)).is_ok());

        for (track, position) in [
            ("not a path", 0),
            ("/trailing/", 0),
            ("//double", 0),
            ("/org/x", -1),
        ] {
            let parsed = parse(&line(track, position));
            assert_eq!(refused(parsed), ErrorCode::BadRequest, "{track} {position}");
        }
    }

    #[test]
    fn a_position_that_is_not_an_integer_is_bad_request() {
        let parsed = parse(r#"{"cmd":"seek","player":"org.mpris.MediaPlayer2.a","offset_us":1.5}"#);
        assert_eq!(refused(parsed), ErrorCode::BadRequest);
    }
}
