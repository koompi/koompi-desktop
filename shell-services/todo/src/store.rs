//! todo.json on this computer: read, changed and written under one lock, so the shell, the daemon and an agent never
//! write over each other. A file that is not a to-do list is left as it is and reported.

use crate::task::Task;
use std::fs::{File, OpenOptions};
use std::io::{self, Write};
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

/// The lock lives beside the list (todo.json.lock), because the list itself is replaced on every write: a lock on the
/// list's own descriptor would be lost with the file it was taken on.
struct Locked {
    path: PathBuf,
    _lock: File,
}

impl Locked {
    fn open(path: &Path, exclusive: bool) -> io::Result<Locked> {
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir)?;
        }
        let mut name = path.as_os_str().to_owned();
        name.push(".lock");
        let lock = OpenOptions::new().read(true).write(true).create(true).truncate(false).open(PathBuf::from(name))?;
        let how = if exclusive { libc::LOCK_EX } else { libc::LOCK_SH };
        // SAFETY: flock on a descriptor this struct owns; released when it is dropped
        if unsafe { libc::flock(lock.as_raw_fd(), how) } != 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(Locked { path: path.to_path_buf(), _lock: lock })
    }

    fn read(&self) -> io::Result<Vec<Task>> {
        let text = match std::fs::read_to_string(&self.path) {
            Ok(text) => text,
            Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(Vec::new()),
            Err(e) => return Err(e),
        };
        if text.trim().is_empty() {
            return Ok(Vec::new());
        }
        serde_json::from_str(&text).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, format!("not a to-do list: {e}")))
    }

    /// Written whole to a file beside it, flushed, then renamed over it: a write that fails part way leaves the list
    /// as it was, never empty.
    fn write(&self, list: &[Task]) -> io::Result<()> {
        let text = serde_json::to_string(list)?;
        let mut name = self.path.as_os_str().to_owned();
        name.push(format!(".{}.tmp", std::process::id()));
        let tmp = PathBuf::from(name);
        let written = (|| {
            let mut file = File::create(&tmp)?;
            file.write_all(text.as_bytes())?;
            file.sync_all()?;
            std::fs::rename(&tmp, &self.path)
        })();
        if written.is_err() {
            let _ = std::fs::remove_file(&tmp);
        }
        written?;
        if let Some(dir) = self.path.parent() {
            File::open(dir).and_then(|d| d.sync_all()).ok();
        }
        Ok(())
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
    Locked::open(path, false)?.read()
}

/// Reads the list, lets `change` change it, gives every task an id, and writes it back if it changed.
pub fn update<T>(path: &Path, change: impl FnOnce(&mut Vec<Task>) -> T) -> io::Result<T> {
    update_then(path, change, |_, out| out)
}

/// `update`, then `then` looks at the list as written, ids and all, still under the lock.
pub fn update_then<T, R>(path: &Path, change: impl FnOnce(&mut Vec<Task>) -> T, then: impl FnOnce(&[Task], T) -> R) -> io::Result<R> {
    let locked = Locked::open(path, true)?;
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
    Ok(then(&list, out))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scratch(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("koompi-todo-store-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir.join("todo.json")
    }

    #[test]
    fn a_write_replaces_the_file_whole_and_leaves_nothing_beside_it() {
        let path = scratch("whole");
        std::fs::write(&path, r#"[{"content":"kept","done":false}]"#).unwrap();
        let id = update_then(&path, |l| l.push(Task::new("new".into())), |l, _| l[1].id.clone()).unwrap();
        assert!(id.is_some());
        let list = read(&path).unwrap();
        assert_eq!(list.iter().map(|t| t.content.as_str()).collect::<Vec<_>>(), ["kept", "new"]);
        let names: Vec<_> = std::fs::read_dir(path.parent().unwrap()).unwrap().map(|e| e.unwrap().file_name().into_string().unwrap()).collect();
        assert!(names.iter().all(|n| n == "todo.json" || n == "todo.json.lock"), "{names:?}");
    }

    #[test]
    fn a_list_that_cannot_be_read_is_left_as_it_is() {
        let path = scratch("bad");
        std::fs::write(&path, "not json").unwrap();
        assert!(update(&path, |l| l.push(Task::new("x".into()))).is_err());
        assert_eq!(std::fs::read_to_string(&path).unwrap(), "not json");
    }

    #[test]
    fn odd_fields_read_as_their_nearest_sense() {
        let list: Vec<Task> = serde_json::from_str(r#"[{"content":"a","priority":7.5,"done":1},{"content":"b","priority":"2","anchor":31.0}]"#).unwrap();
        assert_eq!((list[0].priority, list[0].done), (None, true));
        assert_eq!((list[1].priority, list[1].anchor), (Some(2), Some(31)));
    }
}
