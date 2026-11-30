//! The one request this crate can make, and only when the service has been told it may.
//!
//! `curl` runs it, because a TLS client crate would re-lock the workspace for one GET.
//! The program is whatever [`crate::LyricsConfig::fetch`] names, which is how tests put
//! a stub in its place: it takes [`args`] and must print what `curl` would, the body and
//! then, after a newline, the HTTP status.

use std::ffi::OsStr;
use std::process::Stdio;
use std::time::Duration;

use serde::Deserialize;
use tokio::io::AsyncReadExt;
use tokio::process::Command;

use crate::track::Track;

pub const ENDPOINT: &str = "https://lrclib.net/api/get";

/// Names the program and nothing about the machine or the person: the same string on
/// every install. The service asks clients to identify themselves.
pub const USER_AGENT: &str = concat!(
    "koompi-lyrics/",
    env!("CARGO_PKG_VERSION"),
    " (https://github.com/koompi/koompi-desktop)"
);

const MAX_ANSWER: u64 = 4 * 1024 * 1024;

/// Everything a lookup sends.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Query {
    pub title: String,
    pub artist: String,
    pub album: Option<String>,
    /// Whole seconds; the service accepts 1 to 3600 and is sent nothing outside that.
    pub seconds: Option<i64>,
}

impl Query {
    /// `None` for a track the service cannot be asked about: it needs a title and an
    /// artist.
    pub fn of(track: &Track) -> Option<Self> {
        Some(Self {
            title: track.title()?.trim().to_owned(),
            artist: track.artist()?.trim().to_owned(),
            album: track.album().map(|album| album.trim().to_owned()),
            seconds: track.seconds().filter(|s| (1..=3600).contains(s)),
        })
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Answer {
    Found(String),
    NotFound,
}

#[derive(Debug, thiserror::Error)]
pub enum FetchError {
    #[error("could not run the fetch: {0}")]
    Spawn(std::io::Error),
    #[error("no answer within {0:?}")]
    Timeout(Duration),
    #[error("the fetch failed: {0}")]
    Exit(std::process::ExitStatus),
    #[error("the service answered {0}")]
    Status(u16),
    #[error("unreadable answer: {0}")]
    Unreadable(String),
}

/// `-q` first so no `.curlrc` adds a header, a cookie or a host; `--get` with
/// `--data-urlencode` so every value is encoded by curl and never read as a file.
pub fn args(query: &Query, timeout: Duration) -> Vec<String> {
    let max_time = timeout.as_secs().max(1).to_string();
    let max_size = MAX_ANSWER.to_string();
    let mut args: Vec<String> = [
        "-q",
        "--silent",
        "--proto",
        "=https",
        "--max-time",
        &max_time,
        "--max-filesize",
        &max_size,
        "--user-agent",
        USER_AGENT,
        "--header",
        "Accept: application/json",
        "--write-out",
        "\\n%{http_code}",
        "--get",
    ]
    .into_iter()
    .map(str::to_owned)
    .collect();

    let mut field = |name: &str, value: &str| {
        args.push("--data-urlencode".to_owned());
        args.push(format!("{name}={value}"));
    };
    field("track_name", &query.title);
    field("artist_name", &query.artist);
    if let Some(album) = &query.album {
        field("album_name", album);
    }
    if let Some(seconds) = query.seconds {
        field("duration", &seconds.to_string());
    }
    args.push(ENDPOINT.to_owned());
    args
}

pub async fn fetch(program: &OsStr, query: &Query, timeout: Duration) -> Result<Answer, FetchError> {
    let run = async {
        let mut child = Command::new(program)
            .args(args(query, timeout))
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .kill_on_drop(true)
            .spawn()
            .map_err(FetchError::Spawn)?;
        let mut output = Vec::new();
        if let Some(stdout) = child.stdout.take() {
            stdout
                .take(MAX_ANSWER + 16)
                .read_to_end(&mut output)
                .await
                .map_err(FetchError::Spawn)?;
        }
        let status = child.wait().await.map_err(FetchError::Spawn)?;
        if !status.success() {
            return Err(FetchError::Exit(status));
        }
        answer(&output)
    };
    tokio::time::timeout(timeout, run)
        .await
        .map_err(|_| FetchError::Timeout(timeout))?
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Record {
    synced_lyrics: Option<String>,
    plain_lyrics: Option<String>,
}

/// The body, a newline, then the status `--write-out` printed. 404 is the service's word
/// for "no lyrics", and so is a record with none, which is what an instrumental is.
pub fn answer(output: &[u8]) -> Result<Answer, FetchError> {
    let text = String::from_utf8_lossy(output);
    let (body, code) = text
        .rsplit_once('\n')
        .ok_or_else(|| FetchError::Unreadable("no status line".into()))?;
    let code: u16 = code
        .trim()
        .parse()
        .map_err(|_| FetchError::Unreadable(format!("status {code:?}")))?;
    match code {
        200 => {}
        404 => return Ok(Answer::NotFound),
        other => return Err(FetchError::Status(other)),
    }
    let record: Record =
        serde_json::from_str(body).map_err(|error| FetchError::Unreadable(error.to_string()))?;
    let lyrics = [record.synced_lyrics, record.plain_lyrics]
        .into_iter()
        .flatten()
        .find(|text| !text.trim().is_empty());
    Ok(lyrics.map_or(Answer::NotFound, Answer::Found))
}
