//! The `mpris` state in `PROTOCOL.md`: the crate's players as the wire carries them.
//!
//! A cursor's `read_at` is an `Instant`, which means nothing outside this process, so it
//! is turned into Unix milliseconds the first time the cursor is seen and kept beside it.
//! Re-encoding the same anchor later therefore sends the same `at_ms`, instead of one a
//! rounding step away that a consumer would take for a new anchor.

use std::time::{Instant, SystemTime, UNIX_EPOCH};

use koompi_mpris::{
    Capabilities, ChoiceReason, Metadata, MprisState, PlaybackStatus, Player, PositionCursor,
};
use serde_json::{json, Value};

#[derive(Debug, Clone, PartialEq)]
pub struct View {
    pub active: Option<String>,
    pub reason: ChoiceReason,
    pub players: Vec<PlayerView>,
    /// The crate's watch closed, which is the session bus going away under it.
    pub lost: bool,
}

/// Only what the wire carries, so a volume change, which Chromium sends several times a
/// second on some pages, compares equal and puts no line on stdout.
#[derive(Debug, Clone, PartialEq)]
pub struct PlayerView {
    pub bus_name: String,
    pub identity: String,
    pub desktop_entry: String,
    pub status: PlaybackStatus,
    pub metadata: Metadata,
    pub capabilities: Capabilities,
    pub anchor: Anchor,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Anchor {
    pub position_us: i64,
    pub at_ms: i64,
    pub rate: f64,
    pub advancing: bool,
    /// The crate's cursor this anchor was made from, or taken over by a `read_position`.
    /// It holds exactly as long as the crate keeps that cursor.
    pub source: PositionCursor,
}

impl Default for View {
    fn default() -> Self {
        Self {
            active: None,
            reason: ChoiceReason::Nothing,
            players: Vec::new(),
            lost: false,
        }
    }
}

impl View {
    /// Takes the crate's newest state, keeping every anchor whose cursor the crate did not
    /// move. True when anything the wire carries changed.
    pub fn follow(&mut self, state: &MprisState) -> bool {
        let next = View {
            active: state.active.clone(),
            reason: state.reason,
            players: state
                .players
                .iter()
                .map(|player| self.view_of(player))
                .collect(),
            lost: self.lost,
        };
        if next == *self {
            return false;
        }
        *self = next;
        true
    }

    pub fn player(&self, bus_name: &str) -> Option<&PlayerView> {
        self.players
            .iter()
            .find(|player| player.bus_name == bus_name)
    }

    /// The player's own answer to `Position`, laid over the crate's anchor until the crate
    /// takes a new one. False when it already has while the answer was on its way: the
    /// crate's anchor is then the newer of the two.
    pub fn reanchor(
        &mut self,
        bus_name: &str,
        source: PositionCursor,
        position_us: i64,
        at: SystemTime,
    ) -> bool {
        let Some(player) = self.players.iter_mut().find(|p| p.bus_name == bus_name) else {
            return false;
        };
        if player.anchor.source != source {
            return false;
        }
        player.anchor = Anchor {
            position_us: position_us.max(0),
            at_ms: unix_ms(at),
            rate: source.rate,
            advancing: source.advancing,
            source,
        };
        true
    }

    fn view_of(&self, player: &Player) -> PlayerView {
        let anchor = self
            .player(&player.bus_name)
            .map(|known| &known.anchor)
            .filter(|anchor| anchor.source == player.position)
            .cloned()
            .unwrap_or_else(|| Anchor::of(player.position));
        PlayerView {
            bus_name: player.bus_name.clone(),
            identity: player.identity.clone(),
            desktop_entry: player.desktop_entry.clone(),
            status: player.playback_status,
            metadata: Metadata {
                undecoded: Vec::new(),
                ..player.metadata.clone()
            },
            capabilities: player.capabilities,
            anchor,
        }
    }
}

impl Anchor {
    fn of(cursor: PositionCursor) -> Self {
        let age = Instant::now().saturating_duration_since(cursor.read_at);
        let read = SystemTime::now().checked_sub(age).unwrap_or(UNIX_EPOCH);
        Self {
            position_us: cursor.position_us,
            at_ms: unix_ms(read),
            rate: cursor.rate,
            advancing: cursor.advancing,
            source: cursor,
        }
    }
}

fn unix_ms(at: SystemTime) -> i64 {
    at.duration_since(UNIX_EPOCH).map_or(0, |since| {
        i64::try_from(since.as_millis()).unwrap_or(i64::MAX)
    })
}

pub fn encode(view: &View) -> Value {
    json!({
        "active": view.active,
        "reason": reason(view.reason),
        "players": view.players.iter().map(player).collect::<Vec<_>>(),
    })
}

fn player(player: &PlayerView) -> Value {
    let track = &player.metadata;
    let can = &player.capabilities;
    json!({
        "bus_name": player.bus_name,
        "identity": player.identity,
        "desktop_entry": Some(&player.desktop_entry).filter(|entry| !entry.is_empty()),
        "status": status(player.status),
        "title": track.title,
        "artists": track.artists,
        "album": track.album,
        "art_url": track.art_url,
        "url": track.url,
        "length_us": track.length_us,
        "track_id": track.track_id,
        "can_play": can.play,
        "can_pause": can.pause,
        "can_go_next": can.go_next,
        "can_go_previous": can.go_previous,
        "can_seek": can.seek,
        "position": {
            "position_us": player.anchor.position_us,
            "at_ms": player.anchor.at_ms,
            "rate": player.anchor.rate,
            "advancing": player.anchor.advancing,
        },
    })
}

fn status(status: PlaybackStatus) -> &'static str {
    match status {
        PlaybackStatus::Playing => "playing",
        PlaybackStatus::Paused => "paused",
        PlaybackStatus::Stopped => "stopped",
    }
}

/// Tokens rather than the crate's sentences, which are for a log.
fn reason(reason: ChoiceReason) -> &'static str {
    match reason {
        ChoiceReason::Nothing => "nothing",
        ChoiceReason::Pinned => "pinned",
        ChoiceReason::Only => "only",
        ChoiceReason::Playing => "playing",
        ChoiceReason::MostRecentlyActive => "most_recently_active",
    }
}

#[cfg(test)]
mod tests {
    use std::time::Duration;

    use koompi_service::PollRate;

    use super::*;

    const BUS: &str = "org.mpris.MediaPlayer2.fixture";

    fn player(status: PlaybackStatus, position: PositionCursor) -> Player {
        Player {
            bus_name: BUS.into(),
            owner: ":1.7".into(),
            identity: "Fixture".into(),
            desktop_entry: String::new(),
            can_quit: false,
            can_raise: false,
            playback_status: status,
            metadata: Metadata {
                title: Some("Track".into()),
                ..Metadata::default()
            },
            volume: Some(1.0),
            loop_status: None,
            shuffle: None,
            rate: position.rate,
            minimum_rate: 1.0,
            maximum_rate: 1.0,
            capabilities: Capabilities {
                go_next: true,
                go_previous: false,
                play: true,
                pause: true,
                seek: true,
                control: true,
            },
            position,
            last_active: Instant::now(),
            shadowed: None,
        }
    }

    fn state(player: Player) -> MprisState {
        MprisState {
            active: Some(player.bus_name.clone()),
            reason: ChoiceReason::Only,
            players: vec![player],
            poll_rate: PollRate::NORMAL,
        }
    }

    fn view_of(state: &MprisState) -> View {
        let mut view = View::default();
        view.follow(state);
        view
    }

    #[test]
    fn a_paused_player_encodes_advancing_false() {
        let paused = PositionCursor::new(42_000_000, 1.0, false);
        let wire = encode(&view_of(&state(player(PlaybackStatus::Paused, paused))));

        let position = &wire["players"][0]["position"];
        assert_eq!(position["advancing"], json!(false));
        assert_eq!(position["position_us"], json!(42_000_000));
        assert_eq!(wire["players"][0]["status"], json!("paused"));
    }

    #[test]
    fn at_ms_is_when_the_cursor_was_read_not_when_it_was_seen() {
        let mut cursor = PositionCursor::new(0, 1.0, true);
        cursor.read_at -= Duration::from_secs(3);
        let view = view_of(&state(player(PlaybackStatus::Playing, cursor)));

        let expected = unix_ms(SystemTime::now()) - 3_000;
        assert!((view.players[0].anchor.at_ms - expected).abs() < 50);
    }

    /// No heartbeat: the same anchor, encoded again later, is the same line.
    #[test]
    fn an_unmoved_cursor_keeps_its_at_ms_however_late_it_is_encoded() {
        let playing = state(player(
            PlaybackStatus::Playing,
            PositionCursor::new(0, 1.0, true),
        ));
        let mut view = view_of(&playing);
        let first = encode(&view);

        std::thread::sleep(Duration::from_millis(20));
        assert!(!view.follow(&playing));
        assert_eq!(encode(&view), first);
    }

    #[test]
    fn a_change_the_wire_does_not_carry_is_not_a_change() {
        let mut quiet = player(PlaybackStatus::Playing, PositionCursor::new(0, 1.0, true));
        let mut view = view_of(&state(quiet.clone()));

        quiet.volume = Some(0.3);
        quiet.metadata.undecoded = vec!["xesam:comment".into()];
        assert!(!view.follow(&state(quiet)));
    }

    #[test]
    fn a_read_holds_until_the_crate_takes_a_new_anchor() {
        let cursor = PositionCursor::new(10_000_000, 1.0, true);
        let playing = state(player(PlaybackStatus::Playing, cursor));
        let mut view = view_of(&playing);

        assert!(view.reanchor(BUS, cursor, 9_000_000, SystemTime::now()));
        assert!(!view.follow(&playing));
        assert_eq!(view.players[0].anchor.position_us, 9_000_000);

        let sought = PositionCursor::new(60_000_000, 1.0, true);
        assert!(view.follow(&state(player(PlaybackStatus::Playing, sought))));
        assert_eq!(view.players[0].anchor.position_us, 60_000_000);
    }

    #[test]
    fn a_read_that_lost_the_race_to_a_new_crate_anchor_is_dropped() {
        let before = PositionCursor::new(10_000_000, 1.0, true);
        let after = PositionCursor::new(12_000_000, 1.0, false);
        let mut view = view_of(&state(player(PlaybackStatus::Paused, after)));

        assert!(!view.reanchor(BUS, before, 1, SystemTime::now()));
        assert_eq!(view.players[0].anchor.position_us, 12_000_000);
    }

    #[test]
    fn a_field_the_player_does_not_export_is_null() {
        let wire = encode(&view_of(&state(player(
            PlaybackStatus::Stopped,
            PositionCursor::new(0, 1.0, false),
        ))));
        let player = &wire["players"][0];

        for field in [
            "desktop_entry",
            "album",
            "art_url",
            "url",
            "length_us",
            "track_id",
        ] {
            assert_eq!(player[field], Value::Null, "{field}");
        }
        assert_eq!(player["artists"], json!([]));
        assert_eq!(wire["reason"], json!("only"));
    }
}
