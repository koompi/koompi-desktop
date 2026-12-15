//! How a typed line is read for its date, time, priority and repeat, and the order the list is shown in. Pure and
//! offline: the same words at the same moment always read the same way.
//!
//! A sure reading counts anywhere in the line; the others only at its end, so "Buy Sunday roast" and "March to the
//! office" stay as they are. Words in "quotes" are never read.

use crate::task::{Due, Repeat, Task};
use crate::time::{Day, Moment};
use serde::Serialize;

const WEEKDAYS: [&str; 7] = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
const MONTHS: [&str; 12] = [
    "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december",
];

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize)]
pub struct Parsed {
    pub title: String,
    pub due: String,
    pub priority: u8,
    pub repeat: String,
}

#[derive(Clone, Copy, Default)]
struct Hit {
    len: usize,
    sure: bool,
    priority: Option<u8>,
    repeat: Option<Repeat>,
    date: Option<Day>,
    time: Option<(u32, u32)>,
    at: Option<Moment>,
}

impl Hit {
    fn new(len: usize, sure: bool) -> Hit {
        Hit { len, sure, ..Hit::default() }
    }
}

fn weekday_of(word: &str, short: bool) -> Option<u32> {
    if let Some(i) = WEEKDAYS.iter().position(|w| *w == word) {
        return Some(i as u32);
    }
    if !short {
        return None;
    }
    Some(match word {
        "sun" => 0,
        "mon" => 1,
        "tue" | "tues" => 2,
        "wed" => 3,
        "thu" | "thur" | "thurs" => 4,
        "fri" => 5,
        "sat" => 6,
        _ => return None,
    })
}

/// Khmer day words, spaced off from the rest as a dictation or a careful typist leaves them; "ថ្ងៃ" before a weekday
/// makes it sure, as "on" does in English. "នេះ" (this) and "អាទិត្យ" (the sun, a week) say a day only after "ថ្ងៃ".
fn khmer_day(word: &str) -> Option<&'static str> {
    let body = word.strip_prefix("ថ្ងៃ");
    let said = body.is_some();
    Some(match body.unwrap_or(word) {
        "នេះ" if said => "today",
        "ស្អែក" => "tomorrow",
        "ម្សិលមិញ" => "yesterday",
        "ច័ន្ទ" => "monday",
        "អង្គារ" => "tuesday",
        "ពុធ" => "wednesday",
        "ព្រហស្បតិ៍" => "thursday",
        "សុក្រ" => "friday",
        "សៅរ៍" => "saturday",
        "អាទិត្យ" if said => "sunday",
        _ => return None,
    })
}

fn month_of(word: &str) -> Option<u32> {
    MONTHS
        .iter()
        .position(|m| *m == word || ((3..=4).contains(&word.len()) && m.starts_with(word)))
        .map(|i| i as u32 + 1)
}

fn unit_of(word: &str) -> Option<char> {
    Some(match word {
        "min" | "mins" | "minute" | "minutes" => 'm',
        "h" | "hr" | "hrs" | "hour" | "hours" => 'h',
        "d" | "day" | "days" => 'd',
        "w" | "week" | "weeks" => 'w',
        "month" | "months" => 'M',
        _ => return None,
    })
}

fn day_part(word: &str) -> Option<u32> {
    Some(match word {
        "morning" => 9,
        "afternoon" => 14,
        "evening" => 18,
        "night" => 20,
        _ => return None,
    })
}

fn digits(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
}

fn next_weekday(now: Day, day: u32) -> Day {
    let ahead = (i64::from(day) - i64::from(now.weekday())).rem_euclid(7);
    now.add_days(if ahead == 0 { 7 } else { ahead })
}

/// "5pm", "5:30pm", "17:00", "noon"; with `bare`, a lone hour ("at 5" is the afternoon, "at 9" the morning)
fn clock(word: &str, bare: bool) -> Option<(u32, u32)> {
    if let Some(body) = word.strip_suffix("am").or_else(|| word.strip_suffix("pm")) {
        let pm = word.ends_with("pm");
        let (h, m) = match body.split_once([':', '.']) {
            Some((h, m)) if m.len() == 2 => (h, m),
            Some(_) => return None,
            None => (body, "0"),
        };
        if !digits(h) || h.len() > 2 || !digits(m) {
            return None;
        }
        let (h, m): (u32, u32) = (h.parse().ok()?, m.parse().ok()?);
        return ((1..=12).contains(&h) && m < 60).then_some((h % 12 + if pm { 12 } else { 0 }, m));
    }
    if let Some((h, m)) = word.split_once(':') {
        if digits(h) && h.len() <= 2 && digits(m) && m.len() == 2 {
            let (h, m): (u32, u32) = (h.parse().ok()?, m.parse().ok()?);
            return (h < 24 && m < 60).then_some((h, m));
        }
        return None;
    }
    if word == "noon" {
        return Some((12, 0));
    }
    if bare && digits(word) && word.len() <= 2 {
        let h: u32 = word.parse().ok()?;
        return (h < 24).then_some((if (1..=7).contains(&h) { h + 12 } else { h }, 0));
    }
    None
}

fn ordinal(word: &str) -> Option<u32> {
    let body = ["st", "nd", "rd", "th"].iter().find_map(|s| word.strip_suffix(s)).unwrap_or(word);
    (digits(body) && body.len() <= 2).then(|| body.parse().ok()).flatten()
}

fn month_day(now: Day, month: Option<u32>, day: Option<u32>) -> Option<Day> {
    let (month, day) = (month?, day?);
    let this = Day::new(now.y, month, day)?;
    if this < now {
        return Day::new(now.y + 1, month, day);
    }
    Some(this)
}

fn hit(len: usize, sure: bool, f: impl FnOnce(&mut Hit)) -> Option<Hit> {
    let mut hit = Hit::new(len, sure);
    f(&mut hit);
    Some(hit)
}

/// a day, and the part of it said after it: "tomorrow evening"
fn with_part(words: &[String], i: usize, len: usize, date: Day, sure: bool) -> Option<Hit> {
    let mut hit = Hit::new(len, sure);
    hit.date = Some(date);
    if let Some(h) = words.get(i + len).and_then(|w| day_part(w)) {
        hit.len += 1;
        hit.sure = true;
        hit.time = Some((h, 0));
    }
    Some(hit)
}

/// one word that says it all: "!!", "daily", "tomorrow"
fn read_word(words: &[String], i: usize, now: Moment) -> Option<Hit> {
    match words[i].as_str() {
        "!!" | "!!!" | "p1" => hit(1, true, |h| h.priority = Some(1)),
        "!" | "p2" => hit(1, true, |h| h.priority = Some(2)),
        "p3" => hit(1, true, |h| h.priority = Some(3)),
        "urgent" => hit(1, false, |h| h.priority = Some(1)),
        "daily" => hit(1, false, |h| h.repeat = Some(Repeat::Daily)),
        "weekly" => hit(1, false, |h| h.repeat = Some(Repeat::Weekly)),
        "monthly" => hit(1, false, |h| h.repeat = Some(Repeat::Monthly)),
        "today" => with_part(words, i, 1, now.day, true),
        "tonight" => hit(1, true, |h| (h.date, h.time) = (Some(now.day), Some((20, 0)))),
        "tomorrow" | "tmr" | "tmrw" => with_part(words, i, 1, now.day.add_days(1), true),
        "yesterday" => with_part(words, i, 1, now.day.add_days(-1), true),
        "eod" => hit(1, true, |h| h.time = Some((17, 0))),
        _ => None,
    }
}

/// "every day", "every friday", "this evening", "next week", "next mon"
fn read_lead(w: &str, n: &str, words: &[String], i: usize, now: Moment) -> Option<Hit> {
    match (w, n) {
        ("every", "day") => hit(2, true, |h| h.repeat = Some(Repeat::Daily)),
        ("every", "week") => hit(2, true, |h| h.repeat = Some(Repeat::Weekly)),
        ("every", "month") => hit(2, true, |h| h.repeat = Some(Repeat::Monthly)),
        ("every", "weekday") => hit(2, true, |h| h.repeat = Some(Repeat::Weekdays)),
        ("every", _) => {
            let day = weekday_of(n, true)?;
            let first = now.day.add_days((i64::from(day) - i64::from(now.day.weekday())).rem_euclid(7));
            hit(2, true, |h| (h.repeat, h.date) = (Some(Repeat::Weekly), Some(first)))
        }
        ("this", _) => day_part(n).and_then(|t| hit(2, true, |h| (h.date, h.time) = (Some(now.day), Some((t, 0))))),
        ("next", "week") => hit(2, true, |h| h.date = Some(now.day.add_days(7))),
        ("next", "month") => hit(2, true, |h| h.date = Some(now.day.add_months(1, None))),
        ("next", _) => weekday_of(n, true).and_then(|day| with_part(words, i, 2, next_weekday(now.day, day), true)),
        _ => None,
    }
}

/// "in 2h", "in 3 days", "in a week"
fn read_in(n: &str, n2: &str, now: Moment) -> Option<Hit> {
    let split = n.find(|c: char| !c.is_ascii_digit()).filter(|&k| k > 0 && digits(&n[..k]));
    let (count, unit, len) = match split {
        Some(k) => (n[..k].parse::<i64>().ok(), unit_of(&n[k..]), 2),
        None if n == "a" || n == "an" => (Some(1), unit_of(n2), 3),
        None if digits(n) => (n.parse().ok(), unit_of(n2), 3),
        None => return None,
    };
    let (count, unit) = (count.filter(|c| *c < 1000)?, unit?);
    match unit {
        'm' | 'h' => hit(len, true, |h| h.at = Some(now.add_minutes(count * if unit == 'm' { 1 } else { 60 }))),
        'M' => hit(len, true, |h| h.date = Some(now.day.add_months(count as i32, None))),
        _ => hit(len, true, |h| h.date = Some(now.day.add_days(count * if unit == 'w' { 7 } else { 1 }))),
    }
}

/// "by fri", "due 2026-12-20", "by 5pm": a day or a time; after "this" only a day
fn read_on(w: &str, words: &[String], i: usize, now: Moment) -> Option<Hit> {
    let timed = |h: &Hit| w != "this" && h.sure && (h.time.is_some() || h.at.is_some());
    if let Some(inner) = read(words, i + 1, now).filter(|h| (h.date.is_some() || timed(h)) && h.repeat.is_none() && h.priority.is_none()) {
        return Some(Hit { len: inner.len + 1, sure: true, ..inner });
    }
    let day = weekday_of(words.get(i + 1)?, true)?;
    with_part(words, i, 2, next_weekday(now.day, day), true)
}

fn read(words: &[String], i: usize, now: Moment) -> Option<Hit> {
    let at = |k: usize| words.get(k).map(String::as_str).unwrap_or("");
    let (w, n, n2) = (at(i), at(i + 1), at(i + 2));
    if w.is_empty() {
        return None;
    }
    if let Some(found) = read_word(words, i, now).or_else(|| read_lead(w, n, words, i, now)) {
        return Some(found);
    }
    if w == "in" {
        if let Some(found) = read_in(n, n2, now) {
            return Some(found);
        }
    }
    if matches!(w, "on" | "by" | "due" | "this") {
        if let Some(found) = read_on(w, words, i, now) {
            return Some(found);
        }
    }

    if let Some(day) = weekday_of(w, true) {
        return with_part(words, i, 1, next_weekday(now.day, day), false);
    }
    if let Some(day) = khmer_day(w).and_then(|e| weekday_of(e, false)) {
        return with_part(words, i, 1, next_weekday(now.day, day), w.starts_with("ថ្ងៃ"));
    }

    if let Some(day) = Day::parse(w) {
        return hit(1, true, |h| h.date = Some(day));
    }
    if let Some(day) = month_day(now.day, month_of(w), ordinal(n)).or_else(|| month_day(now.day, month_of(n), ordinal(w))) {
        return hit(2, false, |h| h.date = Some(day));
    }

    if w == "at" {
        if let Some(t) = clock(n, true) {
            // a bare number is a time only where the line ends: "look at 5 houses"
            return hit(2, !digits(n), |h| h.time = Some(t));
        }
    }
    // "5pm" is sure anywhere; "17:00" only at the end, so "Psalm 23:10 notes" stays a title
    clock(w, false).and_then(|t| hit(1, w.ends_with('m'), |h| h.time = Some(t)))
}

struct Token {
    text: String,
    word: String,
    /// joined to the word before by a zero-width space, as Khmer writes its word breaks, not by a space
    glued: bool,
}

const ZWSP: char = '\u{200b}';

/// words, and "quoted words" kept whole and never read. A zero-width space parts words as a space does, and stays in
/// the title where it was.
fn tokenize(raw: &str) -> Vec<Token> {
    let mut out: Vec<Token> = Vec::new();
    let mut rest = raw;
    loop {
        let trimmed = rest.trim_start_matches(|c: char| c.is_whitespace() || c == ZWSP);
        let skipped = &rest[..rest.len() - trimmed.len()];
        let glued = !skipped.is_empty() && skipped.chars().all(|c| c == ZWSP);
        rest = trimmed;
        if rest.is_empty() {
            return join_khmer_days(out);
        }
        if let Some(close) = rest.strip_prefix('"').and_then(|r| r.find('"')) {
            out.push(Token { text: rest[1..close + 1].to_string(), word: String::new(), glued: false });
            rest = &rest[close + 2..];
            continue;
        }
        let end = rest.find(|c: char| c.is_whitespace() || c == ZWSP).unwrap_or(rest.len());
        let text = &rest[..end];
        // Khmer digits read as ours: "៥pm"
        let word: String = text.to_lowercase().chars().map(|c| if ('០'..='៩').contains(&c) { char::from(b'0' + (c as u32 - '០' as u32) as u8) } else { c }).collect();
        let word = word.trim_end_matches([',', ';', '.', '។']).to_string();
        out.push(Token { text: text.to_string(), word, glued });
        rest = &rest[end..];
    }
}

/// "ថ្ងៃ" and the day after it, written apart, are one word: "ថ្ងៃ​ស្អែក"; then the Khmer for today, tomorrow and
/// yesterday read as the English
fn join_khmer_days(tokens: Vec<Token>) -> Vec<Token> {
    let mut out: Vec<Token> = Vec::new();
    for t in tokens {
        if let Some(last) = out.last_mut().filter(|l| l.word == "ថ្ងៃ" && !t.word.is_empty()) {
            let joined = format!("ថ្ងៃ{}", t.word);
            if khmer_day(&joined).is_some() {
                last.text = format!("{}{}{}", last.text, if t.glued { ZWSP } else { ' ' }, t.text);
                last.word = joined;
                continue;
            }
        }
        out.push(t);
    }
    for t in &mut out {
        if let Some(day @ ("today" | "tomorrow" | "yesterday")) = khmer_day(&t.word) {
            t.word = day.to_string();
        }
    }
    out
}

/// a line as typed, read into its title, due, priority and repeat
pub fn parse(text: &str, now: Moment) -> Parsed {
    let raw = text.trim();
    let tokens = tokenize(raw);
    let words: Vec<String> = tokens.iter().map(|t| t.word.clone()).collect();
    let mut used = vec![false; words.len()];
    let mut found = Hit::default();
    let free = |used: &[bool], i: usize, len: usize| used[i..(i + len).min(used.len())].iter().all(|u| !u);
    let mut take = |used: &mut [bool], i: usize, hit: Hit| {
        found.priority = found.priority.or(hit.priority);
        found.repeat = found.repeat.or(hit.repeat);
        found.date = found.date.or(hit.date);
        found.time = found.time.or(hit.time);
        found.at = found.at.or(hit.at);
        used[i..i + hit.len].iter_mut().for_each(|u| *u = true);
    };

    for i in 0..words.len() {
        if used[i] {
            continue;
        }
        if let Some(hit) = read(&words, i, now).filter(|h| h.sure && i + h.len <= words.len()) {
            if free(&used, i, hit.len) {
                take(&mut used, i, hit);
            }
        }
    }
    loop {
        let mut end = words.len();
        while end > 0 && used[end - 1] {
            end -= 1;
        }
        let peeled = (end.saturating_sub(3)..end).find_map(|i| {
            read(&words, i, now).filter(|h| i + h.len == end && free(&used, i, h.len)).map(|h| (i, h))
        });
        match peeled {
            Some((i, hit)) => take(&mut used, i, hit),
            None => break,
        }
    }

    let mut title = String::new();
    for (k, t) in tokens.iter().enumerate().filter(|(k, _)| !used[*k]) {
        if !title.is_empty() {
            title.push(if t.glued && k > 0 && !used[k - 1] { ZWSP } else { ' ' });
        }
        title.push_str(&t.text);
    }
    let title = title.trim();
    // a line that is nothing but a date is a task called that
    if title.is_empty() {
        return Parsed { title: raw.to_string(), ..Parsed::default() };
    }

    let mut due = if let Some(at) = found.at {
        Due::At(at)
    } else if let Some((h, m)) = found.time {
        let mut when = Moment::at(found.date.unwrap_or(now.day), h, m);
        // a time already gone, with no day said, is tomorrow's
        if found.date.is_none() && when <= now {
            when.day = when.day.add_days(1);
        }
        Due::At(when)
    } else if let Some(date) = found.date {
        Due::Day(date)
    } else if found.repeat.is_some() {
        Due::Day(now.day)
    } else {
        Due::None
    };
    if found.repeat == Some(Repeat::Weekdays) {
        due = due.map_day(|mut d| {
            while d.weekday() == 0 || d.weekday() == 6 {
                d = d.add_days(1);
            }
            d
        });
    }
    Parsed {
        title: title.to_string(),
        due: due.to_string(),
        priority: found.priority.unwrap_or(0),
        repeat: found.repeat.map(|r| r.word().to_string()).unwrap_or_default(),
    }
}

/// a task back as a line that parses to itself, for editing: the words in quotes when they would otherwise read as
/// something more, or lose a word to what follows them ("turn the heating on" + a date)
pub fn compose(task: &Task, now: Moment) -> String {
    let mut rest = Vec::new();
    if task.due() != Due::None {
        rest.push(task.due().to_string().replace('T', " "));
    }
    if let Some(r) = task.repeat() {
        rest.push(format!("every {}", r.every()));
    }
    if task.priority() > 0 {
        rest.push(format!("p{}", task.priority()));
    }
    let line = |words: String| std::iter::once(words).chain(rest.iter().cloned()).collect::<Vec<_>>().join(" ");
    let plain = line(task.content.clone());
    let back = parse(&plain, now);
    let same = back.title == task.content
        && back.due == task.due.as_deref().unwrap_or("")
        && back.priority == task.priority()
        && back.repeat == task.repeat.as_deref().unwrap_or("");
    if same || task.content.contains('"') {
        plain
    } else {
        line(format!("\"{}\"", task.content))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    // Tuesday 15 December 2026, 10:00
    fn now() -> Moment {
        Moment::parse("2026-12-15T10:00").unwrap()
    }

    fn p(line: &str, title: &str, due: &str, priority: u8, repeat: &str) {
        let want = Parsed { title: title.into(), due: due.into(), priority, repeat: repeat.into() };
        assert_eq!(parse(line, now()), want, "{line:?}");
    }

    #[test]
    fn reads_dates_times_priorities_and_repeats() {
        p("call Dara tomorrow 5pm !!", "call Dara", "2026-12-16T17:00", 1, "");
        p("report by fri", "report", "2026-12-18", 0, "");
        p("Call mom sun", "Call mom", "2026-12-20", 0, "");
        p("submit next monday evening p2", "submit", "2026-12-21T18:00", 2, "");
        p("water plants in 2h", "water plants", "2026-12-15T12:00", 0, "");
        p("stretch in 30min", "stretch", "2026-12-15T10:30", 0, "");
        p("dentist 25 dec", "dentist", "2026-12-25", 0, "");
        p("renew passport jan 3", "renew passport", "2027-01-03", 0, "");
        p("meet at 5", "meet", "2026-12-15T17:00", 0, "");
        p("send 9am", "send", "2026-12-16T09:00", 0, "");
        p("gym daily", "gym", "2026-12-15", 0, "daily");
        p("standup every weekday at 9:00", "standup", "2026-12-16T09:00", 0, "weekdays");
        p("pay rent every month on dec 31", "pay rent", "2026-12-31", 0, "monthly");
        p("review 2026-12-20 17:00 every week p1", "review", "2026-12-20T17:00", 1, "weekly");
        p("team lunch every friday", "team lunch", "2026-12-18", 0, "weekly");
        p("pay the bill yesterday", "pay the bill", "2026-12-14", 0, "");
        p("ទិញអង្ករ ថ្ងៃស្អែក ៥pm", "ទិញអង្ករ", "2026-12-16T17:00", 0, "");
        p("ថ្ងៃសុក្រ ប្រជុំ !!", "ប្រជុំ", "2026-12-18", 1, "");
        // Khmer marks its word breaks with a zero-width space
        p("ហៅ\u{200b}ទូរស័ព្ទ ថ្ងៃនេះ", "ហៅ\u{200b}ទូរស័ព្ទ", "2026-12-15", 0, "");
        // the kh layout's space key types a zero-width space
        p("ទិញអង្ករ\u{200b}ថ្ងៃស្អែក", "ទិញអង្ករ", "2026-12-16", 0, "");
        p("ទិញអង្ករ\u{200b}ថ្ងៃ\u{200b}ស្អែក\u{200b}៥pm", "ទិញអង្ករ", "2026-12-16T17:00", 0, "");
        p("ប្រជុំ ថ្ងៃ អាទិត្យ", "ប្រជុំ", "2026-12-20", 0, "");
        p("report by 5pm", "report", "2026-12-15T17:00", 0, "");
        p("standup 9:30 daily", "standup", "2026-12-16T09:30", 0, "daily");
    }

    #[test]
    fn leaves_look_alikes_in_the_title() {
        p("Buy Sunday roast", "Buy Sunday roast", "", 0, "");
        p("March to the office", "March to the office", "", 0, "");
        p("look at 5 houses", "look at 5 houses", "", 0, "");
        p("Read \"May 5\" article today", "Read May 5 article", "2026-12-15", 0, "");
        p("tomorrow", "tomorrow", "", 0, "");
        p("ទិញអង្ករ", "ទិញអង្ករ", "", 0, "");
        p("Psalm 23:10 notes", "Psalm 23:10 notes", "", 0, "");
        // "នេះ" alone is "this", and "អាទិត្យ" alone the sun or a week
        p("ធ្វើកិច្ចការនេះ ឱ្យរួច", "ធ្វើកិច្ចការនេះ ឱ្យរួច", "", 0, "");
        p("អានសៀវភៅ នេះ", "អានសៀវភៅ នេះ", "", 0, "");
        p("គម្រោង អាទិត្យ", "គម្រោង អាទិត្យ", "", 0, "");
    }

    fn task(content: &str, due: &str, priority: u8, repeat: &str) -> Task {
        let mut t = Task::new(content.into());
        t.due = (!due.is_empty()).then(|| due.into());
        t.priority = (priority > 0).then_some(priority);
        t.repeat = (!repeat.is_empty()).then(|| repeat.into());
        t
    }

    #[test]
    fn editing_reads_back_the_same() {
        for t in [
            task("call Dara", "2026-12-16T17:00", 1, ""),
            task("Buy Sunday roast", "", 0, ""),
            task("gym", "2026-12-15", 0, "daily"),
            task("fix today's bug", "2026-12-18", 0, ""),
            task("turn the heating on", "2026-12-18", 0, ""),
            task("tomorrow", "", 1, ""),
            task("meet at", "2026-12-16T17:00", 0, ""),
            task("ហៅ\u{200b}ម៉ាក់", "2026-12-16", 0, ""),
        ] {
            let back = parse(&compose(&t, now()), now());
            assert_eq!(
                (back.title.as_str(), back.due.as_str(), back.priority, back.repeat.as_str()),
                (t.content.as_str(), t.due.as_deref().unwrap_or(""), t.priority(), t.repeat.as_deref().unwrap_or(""))
            );
        }
    }

}
