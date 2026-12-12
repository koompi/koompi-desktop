// Where the wire protocol goes: stdout for the shell's own child (the fallback),
// or a Unix socket for koompi-global-menu.service, which outlives the shell. On
// the socket every client gets the current menu when it connects and every
// payload after that; commands from any client are taken.

use std::io::{self, BufRead, BufReader, Write};
use std::os::fd::FromRawFd;
use std::os::unix::net::{UnixDatagram, UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::sync::mpsc::Sender;
use std::time::Duration;

/// Under `$XDG_RUNTIME_DIR`; `koompi-global-menu.socket` and the shell name the same.
pub const SOCKET_NAME: &str = "koompi/global-menu.sock";

/// A shell that stops reading is dropped rather than allowed to stall the daemon;
/// it reconnects and is sent the menu again.
const WRITE_TIMEOUT: Duration = Duration::from_secs(2);

pub enum Wire {
    Line(String),
    StdinClosed,
    Connected(u64, UnixStream),
    Disconnected(u64),
}

pub enum Output {
    Stdout,
    Clients(Clients),
}

#[derive(Default)]
pub struct Clients {
    list: Vec<(u64, UnixStream)>,
    /// The last full payload, which a client connecting later starts from.
    last: Option<String>,
}

impl Output {
    pub fn send(&mut self, payload: &str, full: bool) {
        match self {
            Output::Stdout => {
                let mut out = io::stdout().lock();
                let _ = out.write_all(payload.as_bytes());
                let _ = out.flush();
            }
            Output::Clients(clients) => clients.broadcast(payload, full),
        }
    }
}

impl Clients {
    pub fn add(&mut self, id: u64, stream: UnixStream) {
        let _ = stream.set_write_timeout(Some(WRITE_TIMEOUT));
        let mut client = (id, stream);
        if let Some(last) = &self.last {
            if !deliver(&mut client, last) {
                return;
            }
        }
        self.list.push(client);
    }

    pub fn remove(&mut self, id: u64) {
        self.list.retain(|(c, _)| *c != id);
    }

    fn broadcast(&mut self, payload: &str, full: bool) {
        if full {
            self.last = Some(payload.to_owned());
        }
        self.list.retain_mut(|client| deliver(client, payload));
    }
}

/// False when the client is gone or stuck; its reader sees the shutdown and ends.
fn deliver(client: &mut (u64, UnixStream), payload: &str) -> bool {
    if client.1.write_all(payload.as_bytes()).is_ok() {
        return true;
    }
    let _ = client.1.shutdown(std::net::Shutdown::Both);
    false
}

pub struct Args {
    pub manual: bool,
    pub serve: Option<PathBuf>,
}

pub fn parse_args() -> Result<Args, String> {
    let mut args = Args {
        manual: false,
        serve: None,
    };
    let mut serve = false;
    let mut socket = None;
    let mut it = std::env::args().skip(1);
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "--test" => args.manual = true,
            "--serve" => serve = true,
            "--socket" => socket = Some(PathBuf::from(it.next().ok_or("--socket needs a path")?)),
            other => return Err(format!("unknown argument {other}")),
        }
    }
    if serve {
        let path = socket.or_else(default_socket);
        args.serve = Some(path.ok_or("--serve needs XDG_RUNTIME_DIR or --socket")?);
    }
    Ok(args)
}

pub fn default_socket() -> Option<PathBuf> {
    std::env::var_os("XDG_RUNTIME_DIR").map(|d| PathBuf::from(d).join(SOCKET_NAME))
}

/// The socket systemd passed (`koompi-global-menu.socket`), else one bound here.
/// Under the socket unit the path never goes away while the service restarts, so a
/// shell reconnecting in that moment waits in the backlog instead of falling back.
pub fn listen(path: &Path) -> io::Result<UnixListener> {
    if let Some(listener) = from_systemd() {
        return Ok(listener);
    }
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir)?;
    }
    match UnixListener::bind(path) {
        Err(e) if e.kind() == io::ErrorKind::AddrInUse => {
            if UnixStream::connect(path).is_ok() {
                return Err(io::Error::new(
                    io::ErrorKind::AddrInUse,
                    format!("another daemon is serving {}", path.display()),
                ));
            }
            std::fs::remove_file(path)?;
            UnixListener::bind(path)
        }
        other => other,
    }
}

fn from_systemd() -> Option<UnixListener> {
    let ours = std::env::var("LISTEN_PID").ok()?.parse::<u32>().ok()? == std::process::id();
    let count = std::env::var("LISTEN_FDS").ok()?.parse::<u32>().ok()?;
    if !ours || count < 1 {
        return None;
    }
    // SAFETY: sd_listen_fds(3): with LISTEN_PID naming us, fd 3 is the listening socket systemd passed.
    let passed = unsafe { UnixListener::from_raw_fd(3) };
    // fd 3 comes without close-on-exec, and xprop children would inherit it; the clone has it
    passed.try_clone().ok()
}

/// `READY=1` to `$NOTIFY_SOCKET`, for `Type=notify`: autostart apps are ordered after
/// the service, so they start once the registrar name is owned.
pub fn notify_ready() {
    let Some(target) = std::env::var_os("NOTIFY_SOCKET") else {
        return;
    };
    let Ok(sock) = UnixDatagram::unbound() else {
        return;
    };
    let bytes = target.as_encoded_bytes();
    let sent = match bytes.strip_prefix(b"@") {
        Some(name) => {
            use std::os::linux::net::SocketAddrExt;
            std::os::unix::net::SocketAddr::from_abstract_name(name)
                .and_then(|addr| sock.send_to_addr(b"READY=1", &addr))
        }
        None => sock.send_to(b"READY=1", Path::new(&target)),
    };
    if let Err(e) = sent {
        eprintln!("global-menu: could not tell systemd we are ready: {e}");
    }
}

pub fn spawn_acceptor<E: From<Wire> + Send + 'static>(listener: UnixListener, tx: Sender<E>) {
    std::thread::spawn(move || {
        let mut next: u64 = 0;
        for stream in listener.incoming() {
            let Ok(stream) = stream else { continue };
            let Ok(reader) = stream.try_clone() else {
                continue;
            };
            next += 1;
            let id = next;
            if tx.send(Wire::Connected(id, stream).into()).is_err() {
                return;
            }
            spawn_reader(reader, id, tx.clone());
        }
    });
}

fn spawn_reader<E: From<Wire> + Send + 'static>(stream: UnixStream, id: u64, tx: Sender<E>) {
    std::thread::spawn(move || {
        for line in BufReader::new(stream).lines() {
            let Ok(line) = line else { break };
            if tx.send(Wire::Line(line).into()).is_err() {
                return;
            }
        }
        let _ = tx.send(Wire::Disconnected(id).into());
    });
}

pub fn spawn_stdin_reader<E: From<Wire> + Send + 'static>(tx: Sender<E>) {
    std::thread::spawn(move || {
        for line in io::stdin().lock().lines() {
            let Ok(line) = line else { break };
            if tx.send(Wire::Line(line).into()).is_err() {
                return;
            }
        }
        let _ = tx.send(Wire::StdinClosed.into());
    });
}
