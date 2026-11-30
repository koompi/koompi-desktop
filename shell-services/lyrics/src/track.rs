//! What the service is told about the player: its own types, so this crate needs no
//! player crate, and the daemon maps whatever it follows into them.

use std::ffi::OsString;
use std::os::unix::ffi::OsStringExt;
use std::path::PathBuf;

#[derive(Debug, Clone, Default, PartialEq)]
pub struct Track {
    pub bus_name: String,
    pub title: Option<String>,
    pub artists: Vec<String>,
    pub album: Option<String>,
    pub length_us: Option<i64>,
    pub url: Option<String>,
}

/// A position reading, the shape `koompi-shelld` puts on the wire: at wall-clock
/// `at_ms` the player was `position_us` into the track.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Anchor {
    pub position_us: i64,
    pub at_ms: i64,
    pub rate: f64,
    pub advancing: bool,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Playing {
    pub track: Track,
    pub anchor: Anchor,
}

impl Track {
    pub fn title(&self) -> Option<&str> {
        self.title.as_deref().filter(|title| !title.trim().is_empty())
    }

    /// The first artist, the one a lookup sends.
    pub fn artist(&self) -> Option<&str> {
        self.artists
            .first()
            .map(String::as_str)
            .filter(|artist| !artist.trim().is_empty())
    }

    pub fn album(&self) -> Option<&str> {
        self.album.as_deref().filter(|album| !album.trim().is_empty())
    }

    /// A player with neither a title nor a file has nothing to find lyrics for.
    pub fn is_nothing(&self) -> bool {
        self.title().is_none() && self.url.as_deref().is_none_or(|url| url.trim().is_empty())
    }

    pub fn seconds(&self) -> Option<i64> {
        self.length_us
            .filter(|&us| us > 0)
            .map(|us| (us + 500_000) / 1_000_000)
    }

    pub fn key(&self) -> String {
        key(
            self.artist().unwrap_or(""),
            self.title().unwrap_or(""),
            self.seconds(),
        )
    }

    pub fn sidecar(&self) -> Option<PathBuf> {
        self.url.as_deref().and_then(sidecar_path)
    }
}

impl Anchor {
    /// Where the player is at wall-clock `now_ms`, clamped to the track.
    pub fn position_ms_at(&self, now_ms: i64, length_us: Option<i64>) -> i64 {
        let mut us = self.position_us as f64;
        if self.advancing {
            us += (now_ms - self.at_ms) as f64 * 1000.0 * self.rate;
        }
        let mut us = us.max(0.0) as i64;
        if let Some(length) = length_us.filter(|&length| length > 0) {
            us = us.min(length);
        }
        us / 1000
    }
}

/// Case and spacing never make two keys for one song.
pub fn normalise(text: &str) -> String {
    text.split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .to_lowercase()
}

/// The cache's name for a song: normalised artist and title and the length to the
/// second, hashed so any title is a safe file name. FNV-1a, because it is stable across
/// Rust releases and `DefaultHasher` is not.
pub fn key(artist: &str, title: &str, seconds: Option<i64>) -> String {
    let seconds = seconds.map(|s| s.to_string()).unwrap_or_default();
    let text = format!("{}\u{1f}{}\u{1f}{seconds}", normalise(artist), normalise(title));
    let hash = text.bytes().fold(0xcbf2_9ce4_8422_2325_u64, |hash, byte| {
        (hash ^ u64::from(byte)).wrapping_mul(0x0000_0100_0000_01b3)
    });
    format!("{hash:016x}")
}

/// The `.lrc` beside a local file: `file:///music/a%20b.flac` is `/music/a b.lrc`.
pub fn sidecar_path(url: &str) -> Option<PathBuf> {
    let scheme = url.get(..7)?;
    if !scheme.eq_ignore_ascii_case("file://") {
        return None;
    }
    let rest = &url[7..];
    let path = match rest.strip_prefix("localhost") {
        Some(local) if local.starts_with('/') => local,
        _ if rest.starts_with('/') => rest,
        _ => return None,
    };
    let path = path.split(['?', '#']).next().unwrap_or(path);
    let mut path = PathBuf::from(OsString::from_vec(percent_decode(path)));
    path.file_name()?;
    path.set_extension("lrc");
    Some(path)
}

fn percent_decode(text: &str) -> Vec<u8> {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut at = 0;
    while at < bytes.len() {
        let hex = bytes
            .get(at + 1..at + 3)
            .filter(|pair| bytes[at] == b'%' && pair.iter().all(u8::is_ascii_hexdigit))
            .and_then(|pair| std::str::from_utf8(pair).ok())
            .and_then(|pair| u8::from_str_radix(pair, 16).ok());
        match hex {
            Some(byte) => {
                out.push(byte);
                at += 3;
            }
            None => {
                out.push(bytes[at]);
                at += 1;
            }
        }
    }
    out
}
