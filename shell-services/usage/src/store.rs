//! `usage.json`: whole seconds per day and window class, and nothing else.
//!
//! ```json
//! {"version": 1, "days": {"2026-12-17": {"kitty": 3600, "firefox": 1200}}}
//! ```
//!
//! Written whole beside itself and renamed over, so a write that fails leaves the last
//! one. A file that cannot be read as this is moved aside to `usage.json.corrupt` and a
//! fresh one started: losing the history is better than losing the count.

use std::collections::{BTreeMap, HashMap};
use std::fs::File;
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::day::Day;
use crate::ledger::Ledger;

pub const VERSION: u32 = 1;

#[derive(Serialize, Deserialize)]
struct OnDisk {
    version: u32,
    days: BTreeMap<String, BTreeMap<String, u64>>,
}

/// `$XDG_STATE_HOME/koompi/usage.json`, else `~/.local/state/koompi/usage.json`.
pub fn default_path() -> PathBuf {
    let state = std::env::var_os("XDG_STATE_HOME")
        .filter(|dir| !dir.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| {
            PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".local/state")
        });
    state.join("koompi/usage.json")
}

/// What reading the file found.
#[derive(Debug, PartialEq)]
pub enum Loaded {
    Read(Ledger),
    Missing,
    /// Moved aside to the path given, or left where it was if that failed.
    Corrupt(Option<PathBuf>, String),
}

impl Loaded {
    pub fn ledger(self) -> Ledger {
        match self {
            Loaded::Read(ledger) => ledger,
            _ => Ledger::default(),
        }
    }
}

pub fn load(path: &Path) -> Loaded {
    let text = match std::fs::read_to_string(path) {
        Ok(text) => text,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Loaded::Missing,
        Err(error) => return set_aside(path, error.to_string()),
    };
    match parse(&text) {
        Ok(ledger) => Loaded::Read(ledger),
        Err(why) => set_aside(path, why),
    }
}

fn parse(text: &str) -> Result<Ledger, String> {
    let disk: OnDisk = serde_json::from_str(text).map_err(|error| error.to_string())?;
    if disk.version != VERSION {
        return Err(format!("version {} is not {VERSION}", disk.version));
    }
    let mut ledger = Ledger::default();
    for (day, classes) in disk.days {
        let day = Day::parse(&day).ok_or_else(|| format!("{day} is not a day"))?;
        let classes: HashMap<String, u64> = classes
            .into_iter()
            .filter(|(class, _)| !class.is_empty())
            .map(|(class, seconds)| (class, seconds.saturating_mul(1000)))
            .collect();
        ledger.days.insert(day, classes);
    }
    Ok(ledger)
}

fn set_aside(path: &Path, why: String) -> Loaded {
    let mut aside = path.as_os_str().to_owned();
    aside.push(".corrupt");
    let aside = PathBuf::from(aside);
    let moved = std::fs::rename(path, &aside).is_ok();
    Loaded::Corrupt(moved.then_some(aside), why)
}

pub fn save(path: &Path, ledger: &Ledger) -> io::Result<()> {
    let disk = OnDisk {
        version: VERSION,
        days: ledger
            .days
            .iter()
            .map(|(day, classes)| {
                let classes = classes
                    .iter()
                    .filter(|(_, ms)| **ms >= 1000)
                    .map(|(class, ms)| (class.clone(), ms / 1000))
                    .collect();
                (day.to_string(), classes)
            })
            .collect(),
    };
    let text = serde_json::to_string(&disk)?;
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir)?;
    }
    let mut name = path.as_os_str().to_owned();
    name.push(format!(".{}.tmp", std::process::id()));
    let tmp = PathBuf::from(name);
    let written = (|| {
        let mut file = File::create(&tmp)?;
        file.write_all(text.as_bytes())?;
        file.sync_all()?;
        std::fs::rename(&tmp, path)
    })();
    if written.is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
    written
}
