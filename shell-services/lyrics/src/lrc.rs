//! LRC text: `[mm:ss.xx]` time tags, `[key:value]` headers, or no tags at all.

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Line {
    /// Milliseconds into the track, `None` in plain lyrics.
    pub t_ms: Option<i64>,
    pub text: String,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Lyrics {
    /// False for a file with no time tag at all: the lines are in order and untimed.
    pub synced: bool,
    pub lines: Vec<Line>,
}

impl Lyrics {
    pub fn index_at(&self, position_ms: i64) -> i64 {
        index_at(self.synced, &self.lines, position_ms)
    }

    pub fn next_after(&self, position_ms: i64) -> Option<i64> {
        next_after(self.synced, &self.lines, position_ms)
    }
}

/// The current line: the last one whose time has come, -1 before the first and always
/// for plain lyrics.
pub fn index_at(synced: bool, lines: &[Line], position_ms: i64) -> i64 {
    if !synced {
        return -1;
    }
    let passed = lines.partition_point(|line| line.t_ms.is_some_and(|t| t <= position_ms));
    i64::try_from(passed).unwrap_or(i64::MAX) - 1
}

/// When the current line next changes, if it ever does.
pub fn next_after(synced: bool, lines: &[Line], position_ms: i64) -> Option<i64> {
    if !synced {
        return None;
    }
    lines
        .iter()
        .filter_map(|line| line.t_ms)
        .find(|&t| t > position_ms)
}

enum Tag {
    Time(i64),
    Header { offset_ms: Option<i64> },
    Other,
}

/// An untimed line is kept only in a file with no time tag at all, so a malformed tag in
/// a synced file drops its line and a `[2x]` in plain lyrics stays text.
enum Parsed {
    Timed(Vec<i64>, String),
    Header(Option<i64>),
    Text(String),
}

pub fn parse(text: &str) -> Lyrics {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let mut offset_ms = 0;
    let mut timed = Vec::new();
    let mut plain = Vec::new();

    for line in text.lines() {
        match read_line(line) {
            Parsed::Timed(times, text) => timed.extend(times.into_iter().map(|t| Line {
                t_ms: Some(t),
                text: text.clone(),
            })),
            Parsed::Header(Some(offset)) => offset_ms = offset,
            Parsed::Header(None) => {}
            Parsed::Text(text) => plain.push(text),
        }
    }

    if timed.is_empty() {
        return plain_lyrics(plain);
    }
    // a positive offset shows the lyrics sooner
    for line in &mut timed {
        line.t_ms = line.t_ms.map(|t| t.saturating_sub(offset_ms).max(0));
    }
    timed.sort_by_key(|line| line.t_ms);
    Lyrics {
        synced: true,
        lines: timed,
    }
}

fn plain_lyrics(mut texts: Vec<String>) -> Lyrics {
    while texts.last().is_some_and(String::is_empty) {
        texts.pop();
    }
    let first = texts
        .iter()
        .position(|text| !text.is_empty())
        .unwrap_or(texts.len());
    Lyrics {
        synced: false,
        lines: texts
            .drain(first..)
            .map(|text| Line { t_ms: None, text })
            .collect(),
    }
}

fn read_line(line: &str) -> Parsed {
    let mut rest = line.trim_start();
    let mut times = Vec::new();

    while let Some(after) = rest.strip_prefix('[') {
        let Some(close) = after.find(']') else {
            break;
        };
        match tag(&after[..close]) {
            Tag::Time(ms) => times.push(ms),
            _ if !times.is_empty() => break,
            Tag::Header { offset_ms } => return Parsed::Header(offset_ms),
            Tag::Other => break,
        }
        rest = &after[close + 1..];
    }

    if times.is_empty() {
        Parsed::Text(line.trim().to_owned())
    } else {
        Parsed::Timed(times, rest.trim().to_owned())
    }
}

fn tag(inside: &str) -> Tag {
    if inside.starts_with(|c: char| c.is_ascii_digit()) {
        return time(inside).map_or(Tag::Other, Tag::Time);
    }
    let Some((key, value)) = inside.split_once(':') else {
        return Tag::Other;
    };
    let is_key = key.starts_with(|c: char| c.is_ascii_alphabetic())
        && key.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
    if !is_key {
        return Tag::Other;
    }
    let offset_ms = key
        .eq_ignore_ascii_case("offset")
        .then(|| value.trim().trim_start_matches('+').parse().ok())
        .flatten();
    Tag::Header { offset_ms }
}

/// `mm:ss`, `mm:ss.x`, `mm:ss.xx` or `mm:ss.xxx`, and the same with `:` before the
/// fraction, which some taggers write.
fn time(inside: &str) -> Option<i64> {
    let (minutes, rest) = inside.split_once(':')?;
    let (seconds, fraction) = match rest.find(['.', ':']) {
        Some(at) => (&rest[..at], Some(&rest[at + 1..])),
        None => (rest, None),
    };
    let digits = |s: &str, max: usize| {
        (!s.is_empty() && s.len() <= max && s.bytes().all(|b| b.is_ascii_digit()))
            .then(|| s.parse::<i64>().ok())
            .flatten()
    };
    let minutes = digits(minutes, 4)?;
    let seconds = digits(seconds, 2).filter(|&s| s < 60)?;
    let millis = match fraction {
        None => 0,
        Some(f) => digits(f, 3)? * [100, 10, 1][f.len() - 1],
    };
    Some(minutes * 60_000 + seconds * 1_000 + millis)
}
