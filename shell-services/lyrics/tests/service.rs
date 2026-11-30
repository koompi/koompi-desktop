//! The consent rule end to end, with a stub in curl's place that records every run.
//!
//! Nothing here reaches the network: every config names a stub script in a scratch
//! directory under the target dir, and the cache lives there too.

use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use koompi_lyrics::{
    Anchor, Cached, CommandError, LyricsConfig, LyricsService, LyricsState, Playing, Source,
    Status, Store, Track,
};
use koompi_service::Service;
use tokio::sync::{watch, Mutex};

// a script written while another test forks can be left busy (ETXTBSY) when it runs
static ONE_AT_A_TIME: Mutex<()> = Mutex::const_new(());

const SYNCED: &str = r#"{"instrumental":false,"plainLyrics":"ខ្ញុំ\ntwo","syncedLyrics":"[00:00.50]ខ្ញុំ\n[00:01.00]two"}"#;
const MISSING: &str = r#"{"message":"Failed to find specified track","name":"TrackNotFound","statusCode":404}"#;
const ANSWER: &str = r#"cat "$(dirname "$0")/answer""#;

struct Scratch(PathBuf);

impl Scratch {
    fn new(name: &str) -> Self {
        static NEXT: AtomicUsize = AtomicUsize::new(0);
        let n = NEXT.fetch_add(1, Ordering::Relaxed);
        let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
            .join(format!("lyrics-{name}-{}-{n}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        Self(dir)
    }

    /// A fetch program that appends its arguments, tab-separated, to `runs` and then
    /// does `body`.
    fn config(&self, body: &str, timeout: Duration) -> LyricsConfig {
        let program = self.0.join("fetch");
        let script = format!(
            "#!/bin/sh\n(IFS='\t'; printf '%s\\n' \"$*\") >> \"$(dirname \"$0\")/runs\"\n{body}\n"
        );
        std::fs::write(&program, script).unwrap();
        std::fs::set_permissions(&program, std::fs::Permissions::from_mode(0o755)).unwrap();
        LyricsConfig {
            cache_dir: Some(self.cache()),
            fetch: program.into(),
            timeout,
        }
    }

    fn answer(&self, body: &str, code: u16) {
        std::fs::write(self.0.join("answer"), format!("{body}\n{code}")).unwrap();
    }

    fn runs(&self) -> Vec<String> {
        std::fs::read_to_string(self.0.join("runs"))
            .map(|runs| runs.lines().map(str::to_owned).collect())
            .unwrap_or_default()
    }

    fn cache(&self) -> PathBuf {
        self.0.join("cache")
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn now_ms() -> i64 {
    let since = SystemTime::now().duration_since(UNIX_EPOCH).unwrap();
    i64::try_from(since.as_millis()).unwrap()
}

fn song(title: &str) -> Track {
    Track {
        bus_name: "org.mpris.MediaPlayer2.test".into(),
        title: Some(title.into()),
        artists: vec!["Artist".into(), "Guest".into()],
        album: Some("Album".into()),
        length_us: Some(200_000_000),
        url: None,
    }
}

fn at(track: Track, position_us: i64, advancing: bool) -> Option<Playing> {
    Some(Playing {
        track,
        anchor: Anchor {
            position_us,
            at_ms: now_ms(),
            rate: 1.0,
            advancing,
        },
    })
}

fn title(state: &LyricsState) -> Option<&str> {
    state.track.as_ref()?.title.as_deref()
}

/// The first state that passes `what`, waiting up to five seconds for it.
async fn until(
    states: &mut watch::Receiver<LyricsState>,
    what: impl Fn(&LyricsState) -> bool,
) -> LyricsState {
    let wait = async {
        loop {
            {
                let state = states.borrow_and_update();
                if what(&state) {
                    return state.clone();
                }
            }
            states.changed().await.expect("the service is running");
        }
    };
    tokio::time::timeout(Duration::from_secs(5), wait)
        .await
        .expect("the state within five seconds")
}

fn settled(title_is: &'static str) -> impl Fn(&LyricsState) -> bool {
    move |state| title(state) == Some(title_is) && state.status != Status::Searching
}

#[tokio::test]
async fn nothing_runs_without_consent_and_a_lookup_runs_once_then_comes_from_the_cache() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("consent");
    scratch.answer(SYNCED, 200);
    let (input, rx) = watch::channel(at(song("Song A"), 0, false));
    let service = LyricsService::start(rx, scratch.config(ANSWER, Duration::from_secs(5))).await;
    let mut states = service.subscribe();

    let first = service.state();
    assert_eq!(first.status, Status::NeedsConsent);
    assert_eq!((first.index, first.source, first.lines.len()), (-1, None, 0));
    assert!(scratch.runs().is_empty(), "no process before consent");

    service.lookup().await.unwrap();
    let found = until(&mut states, settled("Song A")).await;
    assert_eq!((found.status, found.source), (Status::Online, Some(Source::Lrclib)));
    assert!(found.synced);
    assert_eq!(found.lines[0].text, "ខ្ញុំ");
    assert_eq!(found.lines[0].t_ms, Some(500));
    let runs = scratch.runs();
    assert_eq!(runs.len(), 1);
    let sent: Vec<&str> = runs[0].split('\t').filter(|arg| arg.contains('=') && !arg.starts_with('=')).collect();
    assert_eq!(sent, ["track_name=Song A", "artist_name=Artist", "album_name=Album", "duration=200"]);

    input.send(at(song("Song B"), 0, false)).unwrap();
    assert_eq!(until(&mut states, settled("Song B")).await.status, Status::NeedsConsent);
    input.send(at(song("Song A"), 0, false)).unwrap();
    let again = until(&mut states, settled("Song A")).await;
    assert_eq!((again.status, again.source), (Status::Cached, Some(Source::Cache)));
    assert_eq!(again.lines, found.lines);
    assert_eq!(scratch.runs().len(), 1, "a replay reads the cache");

    service.configure(true).await.unwrap();
    assert_eq!(scratch.runs().len(), 1, "a cached track is not looked up again");
    input.send(at(song("Song C"), 0, false)).unwrap();
    let online = until(&mut states, settled("Song C")).await;
    assert_eq!(online.status, Status::Online);
    assert_eq!(scratch.runs().len(), 2, "online on: a new track is looked up once");
}

#[tokio::test]
async fn turning_online_on_looks_up_the_waiting_track_and_off_stops_the_next() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("configure");
    scratch.answer(SYNCED, 200);
    let (input, rx) = watch::channel(at(song("Song A"), 0, false));
    let service = LyricsService::start(rx, scratch.config(ANSWER, Duration::from_secs(5))).await;
    let mut states = service.subscribe();

    service.configure(true).await.unwrap();
    assert_eq!(until(&mut states, settled("Song A")).await.status, Status::Online);
    service.configure(false).await.unwrap();
    input.send(at(song("Song B"), 0, false)).unwrap();
    assert_eq!(until(&mut states, settled("Song B")).await.status, Status::NeedsConsent);
    assert_eq!(scratch.runs().len(), 1);
}

#[tokio::test]
async fn not_found_is_remembered_and_forget_clears_it() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("missing");
    scratch.answer(MISSING, 404);
    let (input, rx) = watch::channel(at(song("Song A"), 0, false));
    let service = LyricsService::start(rx, scratch.config(ANSWER, Duration::from_secs(5))).await;
    let mut states = service.subscribe();

    service.lookup().await.unwrap();
    let missing = until(&mut states, settled("Song A")).await;
    assert_eq!((missing.status, missing.source), (Status::NotFound, None));
    let key = song("Song A").key();
    assert!(scratch.cache().join(format!("{key}.none")).is_file());

    input.send(at(song("Song B"), 0, false)).unwrap();
    until(&mut states, settled("Song B")).await;
    input.send(at(song("Song A"), 0, false)).unwrap();
    assert_eq!(until(&mut states, settled("Song A")).await.status, Status::NotFound);
    assert_eq!(scratch.runs().len(), 1, "the marker is believed");

    service.forget().await.unwrap();
    assert!(!scratch.cache().join(format!("{key}.none")).exists());
    assert_eq!(service.state().status, Status::NeedsConsent, "forgotten, and online is off");

    scratch.answer(SYNCED, 200);
    service.lookup().await.unwrap();
    assert_eq!(until(&mut states, settled("Song A")).await.status, Status::Online);
    service.forget().await.unwrap();
    assert!(!scratch.cache().join(format!("{key}.lrc")).exists());
    assert_eq!(scratch.runs().len(), 2);
}

#[tokio::test]
async fn a_failed_or_slow_fetch_is_offline_and_nothing_is_cached() {
    let _one = ONE_AT_A_TIME.lock().await;
    for (body, answer) in [("exit 7", 200), (ANSWER, 500), (ANSWER, 429), ("exec sleep 30", 200)] {
        let scratch = Scratch::new("offline");
        scratch.answer("{}", answer);
        let (input, rx) = watch::channel(at(song("Song A"), 0, false));
        let config = scratch.config(body, Duration::from_secs(1));
        let service = LyricsService::start(rx, config).await;
        let mut states = service.subscribe();

        service.lookup().await.unwrap();
        let failed = until(&mut states, settled("Song A")).await;
        assert_eq!(failed.status, Status::Offline, "{body} {answer}");

        input.send(at(song("Song B"), 0, false)).unwrap();
        until(&mut states, settled("Song B")).await;
        input.send(at(song("Song A"), 0, false)).unwrap();
        let replay = until(&mut states, settled("Song A")).await;
        assert_eq!(replay.status, Status::NeedsConsent, "an outage is not remembered");
        assert_eq!(scratch.runs().len(), 1);
    }
}

#[tokio::test]
async fn a_track_change_kills_the_lookup_in_flight() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("cancel");
    let body = r#"echo $$ > "$(dirname "$0")/pid"; exec sleep 30"#;
    let (input, rx) = watch::channel(at(song("Song A"), 0, false));
    let service = LyricsService::start(rx, scratch.config(body, Duration::from_secs(20))).await;
    let mut states = service.subscribe();

    service.lookup().await.unwrap();
    assert_eq!(service.state().status, Status::Searching);
    let pid = tokio::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Some(pid) = std::fs::read_to_string(scratch.0.join("pid"))
                .ok()
                .and_then(|pid| pid.trim().parse::<u32>().ok())
            {
                return pid;
            }
            tokio::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .expect("the stub started");

    input.send(at(song("Song B"), 0, false)).unwrap();
    assert_eq!(until(&mut states, settled("Song B")).await.status, Status::NeedsConsent);
    let gone = tokio::time::timeout(Duration::from_secs(5), async {
        loop {
            let stat = std::fs::read_to_string(format!("/proc/{pid}/stat")).unwrap_or_default();
            if stat.is_empty() || stat.split(' ').nth(2) == Some("Z") {
                return;
            }
            tokio::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await;
    assert!(gone.is_ok(), "the fetch was killed");
}

fn file_url(path: &Path) -> String {
    let mut url = String::from("file://");
    for &byte in path.as_os_str().as_bytes() {
        if byte.is_ascii_alphanumeric() || b"/-._~".contains(&byte) {
            url.push(char::from(byte));
        } else {
            url.push_str(&format!("%{byte:02X}"));
        }
    }
    url
}

#[tokio::test]
async fn a_sidecar_needs_no_consent_and_the_index_follows_the_anchor() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("sidecar");
    let folder = scratch.0.join("ចម្រៀង music");
    std::fs::create_dir_all(&folder).unwrap();
    std::fs::write(folder.join("my song.lrc"), "[ar:Artist]\n[00:00.00]one\n[00:01.00]two\n[00:02.00]three\n").unwrap();
    let mut track = song("Song A");
    track.url = Some(file_url(&folder.join("my song.flac")));

    let (input, rx) = watch::channel(at(track.clone(), 1_500_000, false));
    let service = LyricsService::start(rx, scratch.config(ANSWER, Duration::from_secs(5))).await;
    let mut states = service.subscribe();

    let local = service.state();
    assert_eq!((local.status, local.source), (Status::Local, Some(Source::Sidecar)));
    assert!(local.synced);
    assert_eq!(local.lines.len(), 3);
    assert_eq!(local.index, 1, "paused at 1.5 s");

    service.lookup().await.unwrap();
    assert_eq!(service.state().status, Status::Local, "nothing to look up");

    input.send(at(track.clone(), 1_900_000, true)).unwrap();
    assert_eq!(until(&mut states, |state| state.index == 2).await.status, Status::Local);

    input.send(at(track.clone(), 200_000, false)).unwrap();
    assert_eq!(until(&mut states, |state| state.index != 2).await.index, 0, "seeked back");
    assert!(scratch.runs().is_empty(), "local lyrics never fetch");

    drop(input);
    let closed = tokio::time::timeout(Duration::from_secs(5), states.changed()).await;
    assert!(matches!(closed, Ok(Err(_))), "the service stops with its input");
}

#[tokio::test]
async fn commands_need_a_track_and_a_lookup_needs_a_title_and_an_artist() {
    let _one = ONE_AT_A_TIME.lock().await;
    let scratch = Scratch::new("commands");
    let (input, rx) = watch::channel(None);
    let service = LyricsService::start(rx, scratch.config(ANSWER, Duration::from_secs(5))).await;
    let mut states = service.subscribe();

    assert_eq!(service.state(), LyricsState::default());
    assert_eq!(service.lookup().await, Err(CommandError::NoTrack));
    assert_eq!(service.forget().await, Err(CommandError::NoTrack));
    assert_eq!(service.configure(true).await, Ok(()), "consent needs no track");
    service.configure(false).await.unwrap();

    let mut video = song("clip");
    video.title = None;
    video.url = Some("file:///nowhere/clip.mkv".into());
    input.send(at(video, 0, false)).unwrap();
    let untitled = until(&mut states, |state| state.track.is_some()).await;
    assert_eq!(untitled.status, Status::NotFound);
    assert_eq!(service.lookup().await, Err(CommandError::Unsearchable));

    let mut blank = song(" ");
    blank.url = None;
    input.send(at(blank, 0, false)).unwrap();
    assert_eq!(until(&mut states, |state| state.track.is_none()).await.status, Status::None);
    assert!(scratch.runs().is_empty());
}

#[tokio::test]
async fn a_not_found_marker_is_believed_for_a_week() {
    let scratch = Scratch::new("week");
    let store = Store::new(Some(scratch.cache()));
    let now = SystemTime::now();
    let day = Duration::from_secs(24 * 60 * 60);

    store.not_found("six", now - 6 * day).await.unwrap();
    store.not_found("eight", now - 8 * day).await.unwrap();
    store.not_found("future", now + day).await.unwrap();
    assert_eq!(store.read("six", now).await, Cached::NotFound);
    assert_eq!(store.read("eight", now).await, Cached::Nothing);
    assert_eq!(store.read("future", now).await, Cached::Nothing, "a clock that went back");

    store.found("six", "[00:01.00]x").await.unwrap();
    assert_eq!(store.read("six", now).await, Cached::Lyrics("[00:01.00]x".into()));
    assert!(!scratch.cache().join("six.none").exists(), "found replaces not found");
    assert_eq!(Store::new(None).read("six", now).await, Cached::Nothing);
}
