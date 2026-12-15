//! todo.json on this computer: read, changed and written under one lock, so the shell, the daemon and an agent never
//! write over each other. A file that is not a to-do list is left as it is and reported.

use crate::task::Task;
use std::fs::{File, OpenOptions};
use std::io::{self, Read, Seek, Write};
use std::os::fd::AsRawFd;
use std::path::{Path, PathBuf};

/// `KOOMPI_TODO_FILE`, else the shell's own: $XDG_STATE_HOME/quickshell/user/todo.json
pub fn default_path() -> PathBuf {
    if let Some(p) = std::env::var_os("KOOMPI_TODO_FILE") {
        return PathBuf::from(p);
    }
    state_dir().join("quickshell/user/todo.json")
}

pub fn state_dir() -> PathBuf {
    std::env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".local/state"))
}

struct Locked {
    file: File,
}

impl Locked {
    fn open(path: &Path) -> io::Result<Locked> {
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir)?;
        }
        let file = OpenOptions::new().read(true).write(true).create(true).truncate(false).open(path)?;
        // SAFETY: flock on a descriptor this struct owns; released when it is dropped
        if unsafe { libc::flock(file.as_raw_fd(), libc::LOCK_EX) } != 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(Locked { file })
    }

    fn read(&mut self) -> io::Result<Vec<Task>> {
        let mut text = String::new();
        self.file.rewind()?;
        self.file.read_to_string(&mut text)?;
        if text.trim().is_empty() {
            return Ok(Vec::new());
        }
        serde_json::from_str(&text).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, format!("not a to-do list: {e}")))
    }

    fn write(&mut self, list: &[Task]) -> io::Result<()> {
        let text = serde_json::to_string(list)?;
        self.file.rewind()?;
        self.file.set_len(0)?;
        self.file.write_all(text.as_bytes())?;
        self.file.sync_data()
    }
}

/// a short id, unique in the list: the time in base 36 and a counter
fn new_id(list: &[Task], seed: &mut u64) -> String {
    loop {
        *seed += 1;
        let mut n = *seed;
        let mut s = String::new();
        while n > 0 {
            s.insert(0, char::from_digit((n % 36) as u32, 36).unwrap_or('0'));
            n /= 36;
        }
        let id = s[s.len().saturating_sub(7)..].to_string();
        if !list.iter().any(|t| t.id.as_deref() == Some(id.as_str())) {
            return id;
        }
    }
}

pub fn read(path: &Path) -> io::Result<Vec<Task>> {
    if !path.exists() {
        return Ok(Vec::new());
    }
    Locked::open(path)?.read()
}

/// Reads the list, lets `change` change it, gives every task an id, and writes it back if it changed.
pub fn update<T>(path: &Path, change: impl FnOnce(&mut Vec<Task>) -> T) -> io::Result<T> {
    let mut locked = Locked::open(path)?;
    let before = locked.read()?;
    let mut list = before.clone();
    let out = change(&mut list);
    let mut seed = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_millis() as u64).unwrap_or(0);
    for i in 0..list.len() {
        if list[i].id.is_none() {
            list[i].id = Some(new_id(&list, &mut seed));
        }
    }
    if list != before {
        locked.write(&list)?;
    }
    Ok(out)
}
