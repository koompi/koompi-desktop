//! The names every MPRIS player exports under.
//!
//! Every read goes through `org.freedesktop.DBus.Properties`, never through a cached
//! proxy property. `Position` is annotated in the spec as not emitting
//! `PropertiesChanged`, so a cache over it would hand out a value that stopped being true
//! the moment it was stored.

/// A player owns a well-known name under this, and nothing else on the bus does.
pub const PREFIX: &str = "org.mpris.MediaPlayer2.";
pub const PATH: &str = "/org/mpris/MediaPlayer2";
pub const ROOT_IFACE: &str = "org.mpris.MediaPlayer2";
pub const PLAYER_IFACE: &str = "org.mpris.MediaPlayer2.Player";
