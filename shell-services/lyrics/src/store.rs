//! Lyrics on this computer: the `.lrc` beside a file, and the cache of what was looked up.
//!
//! The cache is one directory: `<key>.lrc` holds lyrics as they came, and `<key>.none`
//! holds the Unix second a lookup found nothing, which is believed for a week.

use std::io;
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use tokio::io::AsyncReadExt;

pub const NOT_FOUND_FOR: Duration = Duration::from_secs(7 * 24 * 60 * 60);

/// Bigger than any lyrics, smaller than a mistake.
const MAX_FILE: u64 = 1024 * 1024;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Cached {
    Lyrics(String),
    NotFound,
    Nothing,
}

#[derive(Debug, Clone)]
pub struct Store {
    dir: Option<PathBuf>,
}

impl Store {
    /// `None` keeps nothing and finds nothing.
    pub fn new(dir: Option<PathBuf>) -> Self {
        Self { dir }
    }

    /// `$XDG_CACHE_HOME/koompi/lyrics`, else `~/.cache/koompi/lyrics`.
    pub fn default_dir() -> Option<PathBuf> {
        let absolute = |var: &str| {
            std::env::var_os(var)
                .map(PathBuf::from)
                .filter(|path| path.is_absolute())
        };
        let cache = absolute("XDG_CACHE_HOME").or_else(|| absolute("HOME").map(|home| home.join(".cache")))?;
        Some(cache.join("koompi").join("lyrics"))
    }

    pub async fn read(&self, key: &str, now: SystemTime) -> Cached {
        let Some(dir) = &self.dir else {
            return Cached::Nothing;
        };
        if let Some(text) = read_text(&dir.join(format!("{key}.lrc"))).await {
            return Cached::Lyrics(text);
        }
        let marked = read_text(&dir.join(format!("{key}.none")))
            .await
            .and_then(|text| text.trim().parse::<u64>().ok());
        let now = unix_seconds(now);
        match marked {
            Some(at) if at <= now && now - at < NOT_FOUND_FOR.as_secs() => Cached::NotFound,
            _ => Cached::Nothing,
        }
    }

    pub async fn found(&self, key: &str, text: &str) -> io::Result<()> {
        let Some(dir) = &self.dir else {
            return Ok(());
        };
        write(dir, &format!("{key}.lrc"), text).await?;
        remove(&dir.join(format!("{key}.none"))).await
    }

    pub async fn not_found(&self, key: &str, now: SystemTime) -> io::Result<()> {
        let Some(dir) = &self.dir else {
            return Ok(());
        };
        write(dir, &format!("{key}.none"), &unix_seconds(now).to_string()).await
    }

    pub async fn forget(&self, key: &str) -> io::Result<()> {
        let Some(dir) = &self.dir else {
            return Ok(());
        };
        remove(&dir.join(format!("{key}.lrc"))).await?;
        remove(&dir.join(format!("{key}.none"))).await
    }
}

/// A small text file, as UTF-8 where it is and with replacement characters where it is
/// not: plenty of `.lrc` files predate UTF-8.
pub async fn read_text(path: &Path) -> Option<String> {
    let file = tokio::fs::File::open(path).await.ok()?;
    if !file.metadata().await.ok()?.is_file() {
        return None;
    }
    let mut bytes = Vec::new();
    file.take(MAX_FILE).read_to_end(&mut bytes).await.ok()?;
    Some(String::from_utf8_lossy(&bytes).into_owned())
}

/// Through a temporary name, so a reader never sees half a file.
async fn write(dir: &Path, name: &str, text: &str) -> io::Result<()> {
    tokio::fs::create_dir_all(dir).await?;
    let partial = dir.join(format!(".{name}.partial"));
    tokio::fs::write(&partial, text).await?;
    tokio::fs::rename(&partial, dir.join(name)).await
}

async fn remove(path: &Path) -> io::Result<()> {
    match tokio::fs::remove_file(path).await {
        Err(error) if error.kind() != io::ErrorKind::NotFound => Err(error),
        _ => Ok(()),
    }
}

fn unix_seconds(at: SystemTime) -> u64 {
    at.duration_since(UNIX_EPOCH).map_or(0, |since| since.as_secs())
}
