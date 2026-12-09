// Where "which window has focus" comes from.

use std::io::{self, Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;

#[derive(Debug, Clone, Default, PartialEq)]
pub struct ActiveWindow {
    pub pid: i64,
    pub xwayland: bool,
    pub class: String,
    pub address: String,
}

pub struct Hyprland {
    signature: String,
    runtime_dir: PathBuf,
}

pub struct Events {
    stream: UnixStream,
    pending: Vec<u8>,
}

impl Hyprland {
    pub fn from_env() -> io::Result<Self> {
        let signature = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").map_err(|_| {
            io::Error::new(
                io::ErrorKind::NotFound,
                "HYPRLAND_INSTANCE_SIGNATURE is unset; not inside a Hyprland session",
            )
        })?;
        let runtime_dir = std::env::var("XDG_RUNTIME_DIR")
            .map(PathBuf::from)
            .map_err(|_| io::Error::new(io::ErrorKind::NotFound, "XDG_RUNTIME_DIR is unset"))?;

        Ok(Self {
            signature,
            runtime_dir,
        })
    }

    pub fn events(&self) -> io::Result<Events> {
        Ok(Events {
            stream: UnixStream::connect(self.socket(".socket2.sock"))?,
            pending: Vec::new(),
        })
    }

    /// Asks Hyprland for the focused window over its request socket. Spawning
    /// hyprctl on every focus change would cost a process; this is the same wire.
    pub fn active_window(&self) -> io::Result<ActiveWindow> {
        let reply = self.request("j/activewindow")?;
        Ok(parse_active_window(&reply))
    }

    fn request(&self, body: &str) -> io::Result<String> {
        let mut sock = UnixStream::connect(self.socket(".socket.sock"))?;
        sock.write_all(body.as_bytes())?;
        let mut reply = String::new();
        sock.take(1 << 20).read_to_string(&mut reply)?;
        Ok(reply)
    }

    fn socket(&self, name: &str) -> PathBuf {
        self.runtime_dir.join("hypr").join(&self.signature).join(name)
    }
}

/// What a compositor event means for the menu.
#[derive(Debug, Clone, PartialEq)]
pub enum Change {
    /// Focus may have moved: re-resolve.
    Focus,
    /// The window at this address is gone. Focus moves too, and Hyprland hands
    /// the address to the next window it opens, so nothing learned about this
    /// window may be kept under it.
    Closed(String),
}

impl Events {
    /// Blocks until something happened that could change which menu the bar
    /// should show. Returns on every such event, coalescing is the caller's job.
    pub fn wait_for_change(&mut self) -> io::Result<Change> {
        let mut buf = [0u8; 4096];
        loop {
            // Drain whole lines already buffered before reading again, or an
            // event that arrived in the same packet as the previous one is lost.
            while let Some(nl) = self.pending.iter().position(|&b| b == b'\n') {
                let line: Vec<u8> = self.pending.drain(..=nl).collect();
                let line = String::from_utf8_lossy(&line[..line.len() - 1]).into_owned();
                if let Some(change) = parse_event(&line) {
                    return Ok(change);
                }
            }
            let n = self.stream.read(&mut buf)?;
            if n == 0 {
                return Err(io::Error::new(
                    io::ErrorKind::UnexpectedEof,
                    "hyprland closed the event socket",
                ));
            }
            self.pending.extend_from_slice(&buf[..n]);
        }
    }
}

/// Hyprland answers with `{}` when nothing is focused, and the daemon must treat
/// that as "no window" rather than an error.
pub fn parse_active_window(json: &str) -> ActiveWindow {
    let value: serde_json::Value = match serde_json::from_str(json) {
        Ok(v) => v,
        Err(_) => return ActiveWindow::default(),
    };
    ActiveWindow {
        pid: value.get("pid").and_then(|v| v.as_i64()).unwrap_or(0),
        xwayland: value
            .get("xwayland")
            .and_then(|v| v.as_bool())
            .unwrap_or(false),
        class: value
            .get("class")
            .and_then(|v| v.as_str())
            .unwrap_or_default()
            .to_owned(),
        address: value
            .get("address")
            .and_then(|v| v.as_str())
            .unwrap_or_default()
            .to_owned(),
    }
}

/// The change an event line makes, if it is one of the events that can change
/// which menu the bar should be showing.
pub fn parse_event(line: &str) -> Option<Change> {
    const FOCUS: [&str; 4] = [
        "activewindow>>",
        "activewindowv2>>",
        "focusedmon>>",
        "workspace>>",
    ];
    if let Some(address) = line.strip_prefix("closewindow>>") {
        return Some(Change::Closed(window_address(address)));
    }
    FOCUS.iter().any(|e| line.starts_with(e)).then_some(Change::Focus)
}

/// An address as `j/activewindow` spells it. Events carry it as bare hex, the
/// JSON replies with a `0x` in front.
pub fn window_address(raw: &str) -> String {
    let hex = raw.trim();
    let hex = hex.strip_prefix("0x").unwrap_or(hex);
    format!("0x{}", hex.to_ascii_lowercase())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_event_picks_the_events_that_move_focus() {
        assert_eq!(parse_event("activewindow>>kitty,zsh"), Some(Change::Focus));
        assert_eq!(parse_event("activewindowv2>>55aa"), Some(Change::Focus));
        assert_eq!(parse_event("workspace>>2"), Some(Change::Focus));
        assert_eq!(parse_event("createworkspace>>2"), None);
        assert_eq!(parse_event("monitoradded>>DP-1"), None);
    }

    #[test]
    fn a_closed_window_names_its_address_as_activewindow_spells_it() {
        assert_eq!(
            parse_event("closewindow>>55c3a5d25b90"),
            Some(Change::Closed("0x55c3a5d25b90".into()))
        );
        assert_eq!(window_address("0x55AA"), "0x55aa");
        assert_eq!(
            window_address("55aa"),
            parse_active_window(r#"{"address":"0x55aa"}"#).address
        );
    }

    #[test]
    fn parse_active_window_reads_the_fields_the_daemon_uses() {
        let got = parse_active_window(
            r#"{"address":"0x55aa","class":"kitty","pid":4242,"xwayland":true,"title":"zsh"}"#,
        );
        assert_eq!(
            got,
            ActiveWindow {
                pid: 4242,
                xwayland: true,
                class: "kitty".into(),
                address: "0x55aa".into(),
            }
        );
    }

    #[test]
    fn parse_active_window_treats_no_focus_as_no_window() {
        assert_eq!(parse_active_window("{}"), ActiveWindow::default());
        assert_eq!(parse_active_window("not json"), ActiveWindow::default());
    }
}
