//! Lyrics for the track that is playing, and which line is current.
//!
//! Local first: the `.lrc` beside a `file://` track, then the cache of earlier lookups.
//! The network only by consent: the service starts with `online` false, and with nothing
//! on this computer it says `needs_consent` and starts no process. A lookup runs only for
//! [`LyricsService::lookup`], which is consent for one track, or once
//! [`LyricsService::configure`] has turned `online` on.
//!
//! The player is described with this crate's own [`Track`] and [`Anchor`], so it takes
//! no player crate; `koompi-shelld` maps the `mpris` service's view into them.

pub mod lrc;
pub mod online;
pub mod service;
pub mod store;
pub mod track;

pub use lrc::{Line, Lyrics};
pub use online::{Answer, FetchError, Query};
pub use service::{
    CommandError, LyricsConfig, LyricsService, LyricsState, Source, Status, TrackInfo, FETCH_ENV,
    FETCH_TIMEOUT,
};
pub use store::{Cached, Store};
pub use track::{Anchor, Playing, Track};
