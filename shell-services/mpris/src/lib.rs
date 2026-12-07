//! Every MPRIS player on the session bus, followed by signal alone, for koompi-shelld's
//! `mpris` and `lyrics` services.
//!
//! Position is anchored from the bus on the three events that can invalidate it, a status
//! change, a rate change or a new track, plus the `Seeked` signal the spec provides for
//! exactly this, and interpolated in between. See [`PositionCursor`]. Nothing in this
//! crate runs on a schedule; the only wait is the retry after a player claims its bus
//! name before exporting the object behind it.
//!
//! Art is a URL and stays a URL, whether it is `file://`, `http://` or a `data:` blob.
//! Fetching, decoding and drawing it are all somebody else's job, and none of the three
//! can be done without a dependency this crate refuses.
//!
//! ```no_run
//! use koompi_mpris::MprisService;
//! use koompi_service::Service;
//!
//! # async fn run() -> koompi_service::Result<()> {
//! let mpris = MprisService::connect().await?;
//! let state = mpris.state();
//! if let Some(player) = state.players.iter().find(|p| Some(&p.bus_name) == state.active.as_ref()) {
//!     println!("{}: {:?}", player.identity, player.metadata.title);
//! }
//! # Ok(())
//! # }
//! ```

pub mod metadata;
pub mod player;
pub mod priority;
pub mod proxy;
pub mod service;

pub use metadata::{decoded_keys, track_moved, Metadata};
pub use player::{Capabilities, LoopStatus, PlaybackStatus, Player, PositionCursor, Shadowed};
pub use priority::{choose, shadow_of, ChoiceReason};
pub use service::{MprisService, MprisState};
