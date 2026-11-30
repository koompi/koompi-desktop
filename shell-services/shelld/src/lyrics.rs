//! `lyrics`: koompi-lyrics, fed the active player from the view `mpris` publishes.
//!
//! The crate takes no player crate, so this is where a [`View`] becomes its
//! [`Playing`]. It reads the [`crate::mpris::Bus`] `mpris` shares, anchors and
//! `read_position` answers included, and never opens a bus connection of its own.

use std::sync::Arc;

use koompi_lyrics::{
    Anchor, CommandError, LyricsConfig, LyricsService, LyricsState, Playing, Track,
};
use koompi_service::{PollRate, Service};
use serde_json::{json, Value};
use tokio::sync::watch;
use tokio::task::JoinHandle;

use crate::actor::Managed;
use crate::mpris::{self, Bus};
use crate::mpris_wire::View;
use crate::proto::{ErrorCode, Failure, Outcome, Request};

pub enum LyricsCmd {
    Configure { online: bool },
    Lookup,
    Forget,
}

impl LyricsCmd {
    pub fn parse(request: &Request) -> Result<Self, Failure> {
        match request.cmd.as_str() {
            "configure" => Ok(Self::Configure {
                online: request.bool("online")?,
            }),
            "lookup" => Ok(Self::Lookup),
            "forget" => Ok(Self::Forget),
            other => Err(Failure::new(ErrorCode::UnknownCommand, other)),
        }
    }
}

pub struct Lyrics {
    _bus: Arc<Bus>,
    service: LyricsService,
    follow: JoinHandle<()>,
}

impl Drop for Lyrics {
    fn drop(&mut self) {
        self.follow.abort();
    }
}

impl Managed for Lyrics {
    type State = LyricsState;
    type Cmd = LyricsCmd;

    const NAME: &'static str = "lyrics";

    /// Fails exactly as `mpris` would, so a seat with no session bus reads the same in both.
    async fn connect(rate: PollRate) -> koompi_service::Result<Self> {
        let bus = mpris::shared(rate).await?;
        let mut view = bus.watch();
        let (input, rx) = watch::channel(playing(&view.borrow_and_update()));
        let follow = tokio::spawn(follow(view, input));
        let service = LyricsService::start(rx, LyricsConfig::from_env()).await;
        Ok(Self {
            _bus: bus,
            service,
            follow,
        })
    }

    fn watch(&self) -> watch::Receiver<LyricsState> {
        self.service.subscribe()
    }

    fn encode(state: &LyricsState) -> Value {
        encode(state)
    }

    // No `healthy`: losing the session bus ends `follow`, which stops the crate's task
    // and closes its watch, and that is what the actor reconnects on.

    // No `set_poll_rate`: nothing here polls. A line change is a timer set for the moment
    // the line starts.

    async fn apply(self: Arc<Self>, cmd: LyricsCmd) -> Outcome {
        let done = match cmd {
            LyricsCmd::Configure { online } => self.service.configure(online).await,
            LyricsCmd::Lookup => self.service.lookup().await,
            LyricsCmd::Forget => self.service.forget().await,
        };
        done.map_err(|error| {
            let code = match error {
                CommandError::Stopped => ErrorCode::Unavailable,
                CommandError::NoTrack | CommandError::Unsearchable => ErrorCode::BadRequest,
            };
            Failure::new(code, error.to_string())
        })
    }
}

/// Ends when the shared bus is lost, dropping the crate's input.
async fn follow(mut view: watch::Receiver<View>, input: watch::Sender<Option<Playing>>) {
    loop {
        {
            let view = view.borrow_and_update();
            if view.lost {
                return;
            }
            let next = playing(&view);
            input.send_if_modified(|current| {
                let changed = *current != next;
                *current = next;
                changed
            });
        }
        if view.changed().await.is_err() {
            return;
        }
    }
}

/// The active player, as the crate takes it. The anchor is the wire's, so a
/// `read_position` answer moves the lyrics as it moves the seek bar.
pub fn playing(view: &View) -> Option<Playing> {
    let player = view.player(view.active.as_deref()?)?;
    let track = &player.metadata;
    Some(Playing {
        track: Track {
            bus_name: player.bus_name.clone(),
            title: track.title.clone(),
            artists: track.artists.clone(),
            album: track.album.clone(),
            length_us: track.length_us,
            url: track.url.clone(),
        },
        anchor: Anchor {
            position_us: player.anchor.position_us,
            at_ms: player.anchor.at_ms,
            rate: player.anchor.rate,
            advancing: player.anchor.advancing,
        },
    })
}

pub fn encode(state: &LyricsState) -> Value {
    json!({
        "track": state.track.as_ref().map(|track| json!({
            "bus_name": track.bus_name,
            "title": track.title,
            "artist": track.artist,
            "length_us": track.length_us,
        })),
        "status": state.status.as_str(),
        "synced": state.synced,
        "lines": state
            .lines
            .iter()
            .map(|line| json!({"t_ms": line.t_ms, "text": line.text}))
            .collect::<Vec<_>>(),
        "index": state.index,
        "source": state.source.map(|source| source.as_str()),
    })
}

#[cfg(test)]
mod tests {
    use std::sync::Arc;
    use std::time::Instant;

    use koompi_lyrics::{Line, Source, Status, TrackInfo};
    use koompi_mpris::{
        Capabilities, ChoiceReason, Metadata, MprisState, PlaybackStatus, Player, PositionCursor,
    };

    use super::*;

    const BUS: &str = "org.mpris.MediaPlayer2.fixture";

    fn request(line: &str) -> Result<LyricsCmd, Failure> {
        LyricsCmd::parse(&Request::parse(line).unwrap().unwrap())
    }

    fn player(bus_name: &str, title: &str) -> Player {
        Player {
            bus_name: bus_name.into(),
            owner: ":1.7".into(),
            identity: "Fixture".into(),
            desktop_entry: String::new(),
            can_quit: false,
            can_raise: false,
            playback_status: PlaybackStatus::Playing,
            metadata: Metadata {
                title: Some(title.into()),
                artists: vec!["First".into(), "Second".into()],
                album: Some("Album".into()),
                length_us: Some(180_000_000),
                url: Some("file:///music/a%20b.flac".into()),
                ..Metadata::default()
            },
            volume: None,
            loop_status: None,
            shuffle: None,
            rate: 1.0,
            minimum_rate: 1.0,
            maximum_rate: 1.0,
            capabilities: Capabilities {
                go_next: false,
                go_previous: false,
                play: true,
                pause: true,
                seek: true,
                control: true,
            },
            position: PositionCursor::new(42_000_000, 1.0, true),
            last_active: Instant::now(),
            shadowed: None,
        }
    }

    fn view(active: Option<&str>, players: Vec<Player>) -> View {
        let mut view = View::default();
        view.follow(&MprisState {
            active: active.map(str::to_owned),
            reason: ChoiceReason::Playing,
            players,
            poll_rate: PollRate::NORMAL,
        });
        view
    }

    #[test]
    fn configure_wants_a_boolean_and_lookup_and_forget_want_nothing() {
        assert!(matches!(
            request(r#"{"cmd":"configure","online":true}"#),
            Ok(LyricsCmd::Configure { online: true })
        ));
        let Err(missing) = request(r#"{"cmd":"configure","online":"yes"}"#) else {
            panic!("a string is not consent");
        };
        assert_eq!(missing.code, ErrorCode::BadRequest);
        assert!(matches!(request(r#"{"cmd":"lookup"}"#), Ok(LyricsCmd::Lookup)));
        assert!(matches!(request(r#"{"cmd":"forget"}"#), Ok(LyricsCmd::Forget)));

        let Err(other) = request(r#"{"cmd":"seek","offset_us":1}"#) else {
            panic!("a command meant for mpris is not one here");
        };
        assert_eq!(other.code, ErrorCode::UnknownCommand);
    }

    #[test]
    fn the_crate_is_fed_the_active_player_with_the_wires_anchor() {
        let view = view(
            Some(BUS),
            vec![player("org.mpris.MediaPlayer2.other", "Other"), player(BUS, "Song")],
        );
        let playing = playing(&view).expect("an active player");
        assert_eq!(playing.track.bus_name, BUS);
        assert_eq!(playing.track.title.as_deref(), Some("Song"));
        assert_eq!(playing.track.artists, ["First", "Second"]);
        assert_eq!(playing.track.url.as_deref(), Some("file:///music/a%20b.flac"));

        let anchor = &view.player(BUS).unwrap().anchor;
        assert_eq!(playing.anchor.position_us, 42_000_000);
        assert_eq!(playing.anchor.at_ms, anchor.at_ms);
        assert!(playing.anchor.advancing);
    }

    #[test]
    fn no_active_player_is_nothing_playing() {
        assert_eq!(playing(&view(None, vec![player(BUS, "Song")])), None);
    }

    #[test]
    fn the_state_carries_the_fields_the_document_names() {
        let state = LyricsState {
            track: Some(TrackInfo {
                bus_name: BUS.into(),
                title: Some("Song".into()),
                artist: Some("First".into()),
                length_us: Some(180_000_000),
            }),
            status: Status::Local,
            synced: true,
            lines: Arc::from(vec![Line {
                t_ms: Some(1_500),
                text: "សួស្តី".into(),
            }]),
            index: 0,
            source: Some(Source::Sidecar),
        };
        assert_eq!(
            encode(&state),
            json!({
                "track": {"bus_name": BUS, "title": "Song", "artist": "First", "length_us": 180_000_000},
                "status": "local",
                "synced": true,
                "lines": [{"t_ms": 1500, "text": "សួស្តី"}],
                "index": 0,
                "source": "sidecar",
            })
        );

        let none = encode(&LyricsState::default());
        assert_eq!(none["track"], Value::Null);
        assert_eq!(none["status"], json!("none"));
        assert_eq!(none["index"], json!(-1));
        assert_eq!(none["source"], Value::Null);
        assert_eq!(none["lines"], json!([]));
    }
}
