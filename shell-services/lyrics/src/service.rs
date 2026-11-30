//! Follows what is playing, finds its lyrics and says which line is current.
//!
//! One task owns all of it. It wakes for a new player state, a command, a finished fetch,
//! or the moment the next line starts, and for nothing else: there is no poll.

use std::ffi::OsString;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use koompi_service::Service;
use tokio::sync::{mpsc, oneshot, watch};
use tokio::task::JoinHandle;
use tokio::time::Instant;

use crate::lrc::{self, Line, Lyrics};
use crate::online::{self, Answer, FetchError, Query};
use crate::store::{self, Cached, Store};
use crate::track::{Anchor, Playing, Track};

/// Names the program run in place of `curl`, with the same arguments.
pub const FETCH_ENV: &str = "KOOMPI_LYRICS_FETCH";
pub const FETCH_TIMEOUT: Duration = Duration::from_secs(10);

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Status {
    None,
    Local,
    Cached,
    Online,
    Searching,
    NeedsConsent,
    NotFound,
    Offline,
}

impl Status {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::Local => "local",
            Self::Cached => "cached",
            Self::Online => "online",
            Self::Searching => "searching",
            Self::NeedsConsent => "needs_consent",
            Self::NotFound => "not_found",
            Self::Offline => "offline",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Source {
    Sidecar,
    Cache,
    Lrclib,
}

impl Source {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Sidecar => "sidecar",
            Self::Cache => "cache",
            Self::Lrclib => "lrclib",
        }
    }
}

#[derive(Debug, Clone, PartialEq)]
pub struct TrackInfo {
    pub bus_name: String,
    pub title: Option<String>,
    /// The first artist, the one a lookup sends.
    pub artist: Option<String>,
    pub length_us: Option<i64>,
}

#[derive(Debug, Clone, PartialEq)]
pub struct LyricsState {
    pub track: Option<TrackInfo>,
    pub status: Status,
    pub synced: bool,
    pub lines: Arc<[Line]>,
    /// The current line, -1 before the first and always for plain lyrics.
    pub index: i64,
    pub source: Option<Source>,
}

impl Default for LyricsState {
    fn default() -> Self {
        Self {
            track: None,
            status: Status::None,
            synced: false,
            lines: Arc::from([]),
            index: -1,
            source: None,
        }
    }
}

#[derive(Debug, Clone)]
pub struct LyricsConfig {
    /// `None` caches nothing.
    pub cache_dir: Option<PathBuf>,
    pub fetch: OsString,
    pub timeout: Duration,
}

impl LyricsConfig {
    pub fn from_env() -> Self {
        Self {
            cache_dir: Store::default_dir(),
            fetch: std::env::var_os(FETCH_ENV)
                .filter(|program| !program.is_empty())
                .unwrap_or_else(|| "curl".into()),
            timeout: FETCH_TIMEOUT,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, thiserror::Error)]
pub enum CommandError {
    #[error("nothing is playing")]
    NoTrack,
    #[error("the track has no title and artist to look up")]
    Unsearchable,
    #[error("the lyrics service has stopped")]
    Stopped,
}

enum Command {
    Configure(bool),
    Lookup,
    Forget,
}

type Request = (Command, oneshot::Sender<Result<(), CommandError>>);

/// Starts with `online` false. Nothing here reaches the network until [`Self::lookup`]
/// or [`Self::configure`] says it may.
pub struct LyricsService {
    rx: watch::Receiver<LyricsState>,
    commands: mpsc::Sender<Request>,
    task: JoinHandle<()>,
}

impl Drop for LyricsService {
    fn drop(&mut self) {
        self.task.abort();
    }
}

impl Service for LyricsService {
    type State = LyricsState;

    fn state(&self) -> LyricsState {
        self.rx.borrow().clone()
    }

    fn subscribe(&self) -> watch::Receiver<LyricsState> {
        self.rx.clone()
    }
}

impl LyricsService {
    /// Resolves what is playing now before returning, so the first state is already an
    /// answer. The service stops, and its watch closes, when `input`'s sender is dropped.
    pub async fn start(mut input: watch::Receiver<Option<Playing>>, config: LyricsConfig) -> Self {
        let mut follower = Follower::new(config);
        let first = input.borrow_and_update().clone();
        follower.follow(first).await;

        let (tx, rx) = watch::channel(follower.snapshot());
        let (commands, requests) = mpsc::channel(16);
        let task = tokio::spawn(run(follower, input, requests, tx));
        Self { rx, commands, task }
    }

    /// `online` true lets every track with no local lyrics be looked up, starting with
    /// the current one if it is waiting for consent.
    pub async fn configure(&self, online: bool) -> Result<(), CommandError> {
        self.ask(Command::Configure(online)).await
    }

    /// Looks up the current track once, whatever `online` says. A no-op while lyrics
    /// are showing or a lookup is under way.
    pub async fn lookup(&self) -> Result<(), CommandError> {
        self.ask(Command::Lookup).await
    }

    /// Deletes the current track's cache entry, found or not found, and resolves the
    /// track again.
    pub async fn forget(&self) -> Result<(), CommandError> {
        self.ask(Command::Forget).await
    }

    async fn ask(&self, command: Command) -> Result<(), CommandError> {
        let (reply, answer) = oneshot::channel();
        self.commands
            .send((command, reply))
            .await
            .map_err(|_| CommandError::Stopped)?;
        answer.await.map_err(|_| CommandError::Stopped)?
    }
}

async fn run(
    mut follower: Follower,
    mut input: watch::Receiver<Option<Playing>>,
    mut requests: mpsc::Receiver<Request>,
    tx: watch::Sender<LyricsState>,
) {
    loop {
        let wake = follower.next_change(now_ms()).map(|wait| Instant::now() + wait);
        tokio::select! {
            changed = input.changed() => {
                if changed.is_err() {
                    return;
                }
                let playing = input.borrow_and_update().clone();
                follower.follow(playing).await;
            }
            request = requests.recv() => {
                let Some((command, reply)) = request else {
                    return;
                };
                let outcome = follower.command(command).await;
                publish(&tx, follower.snapshot());
                let _ = reply.send(outcome);
            }
            answer = joined(&mut follower.fetch), if follower.fetch.is_some() => {
                follower.fetch = None;
                follower.fetched(answer).await;
            }
            _ = sleep_until(wake), if wake.is_some() => follower.reindex(),
        }
        publish(&tx, follower.snapshot());
    }
}

/// A command's answer goes out after the state it produced, so it is never stale.
fn publish(tx: &watch::Sender<LyricsState>, next: LyricsState) {
    tx.send_if_modified(|state| {
        let changed = *state != next;
        *state = next;
        changed
    });
}

/// A lookup in flight. Dropping it kills the fetch, which is how a track change or an
/// unsubscribe stops one.
struct Fetch(JoinHandle<Result<Answer, FetchError>>);

impl Drop for Fetch {
    fn drop(&mut self) {
        self.0.abort();
    }
}

async fn joined(fetch: &mut Option<Fetch>) -> Result<Answer, FetchError> {
    match fetch {
        Some(Fetch(handle)) => handle
            .await
            .unwrap_or_else(|error| Err(FetchError::Unreadable(error.to_string()))),
        None => std::future::pending().await,
    }
}

async fn sleep_until(deadline: Option<Instant>) {
    match deadline {
        Some(deadline) => tokio::time::sleep_until(deadline).await,
        None => std::future::pending().await,
    }
}

fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |since| i64::try_from(since.as_millis()).unwrap_or(i64::MAX))
}

struct Follower {
    store: Store,
    fetch_with: OsString,
    timeout: Duration,
    online: bool,
    now: Option<Now>,
    fetch: Option<Fetch>,
}

/// The track being followed and what is known about its lyrics.
struct Now {
    track: Track,
    anchor: Anchor,
    status: Status,
    source: Option<Source>,
    synced: bool,
    lines: Arc<[Line]>,
    index: i64,
}

impl Follower {
    fn new(config: LyricsConfig) -> Self {
        Self {
            store: Store::new(config.cache_dir),
            fetch_with: config.fetch,
            timeout: config.timeout,
            online: false,
            now: None,
            fetch: None,
        }
    }

    async fn follow(&mut self, playing: Option<Playing>) {
        let Some(Playing { track, anchor }) = playing.filter(|p| !p.track.is_nothing()) else {
            self.fetch = None;
            self.now = None;
            return;
        };
        if let Some(now) = self.now.as_mut().filter(|now| now.track == track) {
            now.anchor = anchor;
            now.reindex(now_ms());
            return;
        }
        self.fetch = None;
        self.now = Some(Now::new(track, anchor));
        self.resolve().await;
    }

    /// The beside-the-file `.lrc`, then the cache, then the network if it is allowed.
    async fn resolve(&mut self) {
        let Some(track) = self.now.as_ref().map(|now| now.track.clone()) else {
            return;
        };
        if let Some(path) = track.sidecar() {
            if let Some(lyrics) = store::read_text(&path).await.and_then(|text| shown(&text)) {
                return self.show(Status::Local, Source::Sidecar, lyrics);
            }
        }
        if Query::of(&track).is_none() {
            return self.clear(Status::NotFound);
        }
        match self.store.read(&track.key(), SystemTime::now()).await {
            Cached::Lyrics(text) => {
                if let Some(lyrics) = shown(&text) {
                    return self.show(Status::Cached, Source::Cache, lyrics);
                }
            }
            Cached::NotFound => return self.clear(Status::NotFound),
            Cached::Nothing => {}
        }
        if self.online {
            self.search();
        } else {
            self.clear(Status::NeedsConsent);
        }
    }

    fn search(&mut self) {
        let Some(query) = self.now.as_ref().and_then(|now| Query::of(&now.track)) else {
            return;
        };
        let program = self.fetch_with.clone();
        let timeout = self.timeout;
        self.fetch = Some(Fetch(tokio::spawn(async move {
            online::fetch(&program, &query, timeout).await
        })));
        self.clear(Status::Searching);
    }

    async fn fetched(&mut self, answer: Result<Answer, FetchError>) {
        let Some(key) = self.now.as_ref().map(|now| now.track.key()) else {
            return;
        };
        let found = match answer {
            Ok(Answer::Found(text)) => shown(&text).map(|lyrics| (lyrics, text)),
            Ok(Answer::NotFound) => None,
            Err(_) => return self.clear(Status::Offline),
        };
        // a cache that cannot be written still shows what was found
        match found {
            Some((lyrics, text)) => {
                let _ = self.store.found(&key, &text).await;
                self.show(Status::Online, Source::Lrclib, lyrics);
            }
            None => {
                let _ = self.store.not_found(&key, SystemTime::now()).await;
                self.clear(Status::NotFound);
            }
        }
    }

    async fn command(&mut self, command: Command) -> Result<(), CommandError> {
        match command {
            Command::Configure(online) => {
                self.online = online;
                if online && self.status() == Some(Status::NeedsConsent) {
                    self.search();
                }
            }
            Command::Lookup => {
                let now = self.now.as_ref().ok_or(CommandError::NoTrack)?;
                Query::of(&now.track).ok_or(CommandError::Unsearchable)?;
                let waiting = [Status::NeedsConsent, Status::NotFound, Status::Offline];
                if waiting.contains(&now.status) {
                    self.search();
                }
            }
            Command::Forget => {
                let key = self.now.as_ref().ok_or(CommandError::NoTrack)?.track.key();
                let _ = self.store.forget(&key).await;
                self.fetch = None;
                self.resolve().await;
            }
        }
        Ok(())
    }

    fn status(&self) -> Option<Status> {
        self.now.as_ref().map(|now| now.status)
    }

    fn show(&mut self, status: Status, source: Source, lyrics: Lyrics) {
        if let Some(now) = &mut self.now {
            now.status = status;
            now.source = Some(source);
            now.synced = lyrics.synced;
            now.lines = lyrics.lines.into();
            now.reindex(now_ms());
        }
    }

    fn clear(&mut self, status: Status) {
        if let Some(now) = &mut self.now {
            now.status = status;
            now.source = None;
            now.synced = false;
            now.lines = Arc::from([]);
            now.index = -1;
        }
    }

    fn reindex(&mut self) {
        if let Some(now) = &mut self.now {
            now.reindex(now_ms());
        }
    }

    fn next_change(&self, now_ms: i64) -> Option<Duration> {
        self.now.as_ref()?.next_change(now_ms)
    }

    fn snapshot(&self) -> LyricsState {
        let Some(now) = &self.now else {
            return LyricsState::default();
        };
        LyricsState {
            track: Some(TrackInfo {
                bus_name: now.track.bus_name.clone(),
                title: now.track.title().map(str::to_owned),
                artist: now.track.artist().map(str::to_owned),
                length_us: now.track.length_us,
            }),
            status: now.status,
            synced: now.synced,
            lines: Arc::clone(&now.lines),
            index: now.index,
            source: now.source,
        }
    }
}

/// Lyrics worth showing: an empty file or answer is no lyrics at all.
fn shown(text: &str) -> Option<Lyrics> {
    Some(lrc::parse(text)).filter(|lyrics| !lyrics.lines.is_empty())
}

impl Now {
    fn new(track: Track, anchor: Anchor) -> Self {
        Self {
            track,
            anchor,
            status: Status::NotFound,
            source: None,
            synced: false,
            lines: Arc::from([]),
            index: -1,
        }
    }

    fn position_ms(&self, now_ms: i64) -> i64 {
        self.anchor.position_ms_at(now_ms, self.track.length_us)
    }

    fn reindex(&mut self, now_ms: i64) {
        self.index = lrc::index_at(self.synced, &self.lines, self.position_ms(now_ms));
    }

    /// How long until the current line changes, if the player is moving towards a line
    /// that starts inside the track.
    fn next_change(&self, now_ms: i64) -> Option<Duration> {
        if !self.anchor.advancing || self.anchor.rate <= 0.0 {
            return None;
        }
        let position = self.position_ms(now_ms);
        let next = lrc::next_after(self.synced, &self.lines, position)?;
        if self.track.length_us.is_some_and(|length| length > 0 && next * 1000 > length) {
            return None;
        }
        let wait = ((next - position) as f64 / self.anchor.rate).ceil().max(1.0);
        Some(Duration::from_millis(wait as u64))
    }
}
