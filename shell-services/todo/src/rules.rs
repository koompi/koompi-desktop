//! How a typed line is read for its date, time, priority and repeat, and the order the list is shown in. Pure and
//! offline: the same words at the same moment always read the same way.
//!
//! A sure reading counts anywhere in the line; the others only at its end, so "Buy Sunday roast" and "March to the
//! office" stay as they are. Words in "quotes" are never read.

use crate::task::{Due, Repeat, Task};
use crate::time::{Day, Moment};
use serde::{Deserialize, Serialize};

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
/// makes it sure, as "on" does in English
fn khmer_day(word: &str) -> Option<&'static str> {
    Some(match word.strip_prefix("ថ្ងៃ").unwrap_or(word) {
        "នេះ" => "today",
        "ស្អែក" => "tomorrow",
        "ម្សិលមិញ" => "yesterday",
        "ច័ន្ទ" => "monday",
        "អង្គារ" => "tuesday",
        "ពុធ" => "wednesday",
        "ព្រហស្បតិ៍" => "thursday",
        "សុក្រ" => "friday",
        "សៅរ៍" => "saturday",
        "អាទិត្យ" => "sunday",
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

fn read(words: &[String], i: usize, now: Moment) -> Option<Hit> {
    let at = |k: usize| words.get(k).map(String::as_str).unwrap_or("");
    let (w, n, n2) = (at(i), at(i + 1), at(i + 2));
    if w.is_empty() {
        return None;
    }
    let with = |len, sure, f: &dyn Fn(&mut Hit)| {
        let mut hit = Hit::new(len, sure);
        f(&mut hit);
        Some(hit)
    };
    // a day, and the part of it said after it: "tomorrow evening"
    let with_part = |len: usize, date: Day, sure: bool| {
        let mut hit = Hit::new(len, sure);
        hit.date = Some(date);
        if let Some(h) = day_part(at(i + len)) {
            hit.len += 1;
            hit.sure = true;
            hit.time = Some((h, 0));
        }
        Some(hit)
    };

    match w {
        "!!" | "!!!" | "p1" => return with(1, true, &|h| h.priority = Some(1)),
        "!" | "p2" => return with(1, true, &|h| h.priority = Some(2)),
        "p3" => return with(1, true, &|h| h.priority = Some(3)),
        "urgent" => return with(1, false, &|h| h.priority = Some(1)),
        "daily" => return with(1, false, &|h| h.repeat = Some(Repeat::Daily)),
        "weekly" => return with(1, false, &|h| h.repeat = Some(Repeat::Weekly)),
        "monthly" => return with(1, false, &|h| h.repeat = Some(Repeat::Monthly)),
        "today" => return with_part(1, now.day, true),
        "tonight" => return with(1, true, &|h| (h.date, h.time) = (Some(now.day), Some((20, 0)))),
        "tomorrow" | "tmr" | "tmrw" => return with_part(1, now.day.add_days(1), true),
        "yesterday" => return with_part(1, now.day.add_days(-1), true),
        "eod" => return with(1, true, &|h| h.time = Some((17, 0))),
        _ => {}
    }

    if w == "every" {
        let repeat = match n {
            "day" => Some(Repeat::Daily),
            "week" => Some(Repeat::Weekly),
            "month" => Some(Repeat::Monthly),
            "weekday" => Some(Repeat::Weekdays),
            _ => None,
        };
        if let Some(r) = repeat {
            return with(2, true, &|h| h.repeat = Some(r));
        }
        if let Some(day) = weekday_of(n, true) {
            let first = now.day.add_days((i64::from(day) - i64::from(now.day.weekday())).rem_euclid(7));
            return with(2, true, &|h| (h.repeat, h.date) = (Some(Repeat::Weekly), Some(first)));
        }
    }

    if w == "this" {
        if let Some(h) = day_part(n) {
            return with(2, true, &|hit| (hit.date, hit.time) = (Some(now.day), Some((h, 0))));
        }
    }

    if w == "in" {
        let split = n.find(|c: char| !c.is_ascii_digit()).filter(|&k| k > 0 && digits(&n[..k]));
        let (count, unit, len) = match split {
            Some(k) => (n[..k].parse::<i64>().ok(), unit_of(&n[k..]), 2),
            None if n == "a" || n == "an" => (Some(1), unit_of(n2), 3),
            None if digits(n) => (n.parse().ok(), unit_of(n2), 3),
            None => (None, None, 0),
        };
        if let (Some(count), Some(unit)) = (count.filter(|c| *c < 1000), unit) {
            return match unit {
                'm' | 'h' => with(len, true, &|h| h.at = Some(now.add_minutes(count * if unit == 'm' { 1 } else { 60 }))),
                'M' => with(len, true, &|h| h.date = Some(now.day.add_months(count as i32, None))),
                _ => with(len, true, &|h| h.date = Some(now.day.add_days(count * if unit == 'w' { 7 } else { 1 }))),
            };
        }
    }

    if w == "next" {
        match n {
            "week" => return with(2, true, &|h| h.date = Some(now.day.add_days(7))),
            "month" => return with(2, true, &|h| h.date = Some(now.day.add_months(1, None))),
            _ => {
                if let Some(day) = weekday_of(n, true) {
                    return with_part(2, next_weekday(now.day, day), true);
                }
            }
        }
    }

    if matches!(w, "on" | "by" | "due" | "this") {
        if let Some(inner) = read(words, i + 1, now).filter(|h| h.date.is_some() && h.repeat.is_none()) {
            return Some(Hit { len: inner.len + 1, sure: true, ..inner });
        }
        if let Some(day) = weekday_of(n, true) {
            return with_part(2, next_weekday(now.day, day), true);
        }
    }

    if let Some(day) = weekday_of(w, true) {
        return with_part(1, next_weekday(now.day, day), false);
    }
    if let Some(day) = khmer_day(w).and_then(|e| weekday_of(e, false)) {
        return with_part(1, next_weekday(now.day, day), w.starts_with("ថ្ងៃ"));
    }

    if let Some(day) = Day::parse(w) {
        return with(1, true, &|h| h.date = Some(day));
    }
    if let Some(day) = month_day(now.day, month_of(w), ordinal(n)).or_else(|| month_day(now.day, month_of(n), ordinal(w))) {
        return with(2, false, &|h| h.date = Some(day));
    }

    if w == "at" {
        if let Some(t) = clock(n, true) {
            // a bare number is a time only where the line ends: "look at 5 houses"
            return with(2, !digits(n), &|h| h.time = Some(t));
        }
    }
    clock(w, false).and_then(|t| with(1, w != "noon", &|h| h.time = Some(t)))
}

struct Token {
    text: String,
    word: String,
}

/// words, and "quoted words" kept whole and never read
fn tokenize(raw: &str) -> Vec<Token> {
    let mut out = Vec::new();
    let mut rest = raw;
    loop {
        rest = rest.trim_start();
        if rest.is_empty() {
            return out;
        }
        if let Some(close) = rest.strip_prefix('"').and_then(|r| r.find('"')) {
            out.push(Token { text: rest[1..close + 1].to_string(), word: String::new() });
            rest = &rest[close + 2..];
            continue;
        }
        let end = rest.find(char::is_whitespace).unwrap_or(rest.len());
        let text = &rest[..end];
        // Khmer digits read as ours: "៥pm"
        let word: String = text.to_lowercase().chars().map(|c| if ('០'..='៩').contains(&c) { char::from(b'0' + (c as u32 - '០' as u32) as u8) } else { c }).collect();
        let word = word.trim_end_matches([',', ';', '.', '។']);
        let word = match khmer_day(word) {
            Some(day @ ("today" | "tomorrow" | "yesterday")) => day.to_string(),
            _ => word.to_string(),
        };
        out.push(Token { text: text.to_string(), word });
        rest = &rest[end..];
    }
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

    let title = tokens.iter().zip(&used).filter(|(_, u)| !**u).map(|(t, _)| t.text.as_str()).collect::<Vec<_>>().join(" ");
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

/// a task back as a line that parses to itself, for editing
pub fn compose(task: &Task, now: Moment) -> String {
    let read = parse(&task.content, now);
    let literal = !read.due.is_empty() || read.priority > 0 || !read.repeat.is_empty();
    let mut out = vec![if literal { format!("\"{}\"", task.content) } else { task.content.clone() }];
    if task.due() != Due::None {
        out.push(task.due().to_string().replace('T', " "));
    }
    if let Some(r) = task.repeat() {
        out.push(format!("every {}", r.every()));
    }
    if task.priority() > 0 {
        out.push(format!("p{}", task.priority()));
    }
    out.join(" ")
}

/// when a repeating task is due after this one: the first time still ahead
pub fn next_due(task: &Task, now: Moment) -> Due {
    let repeat = task.repeat().unwrap_or(Repeat::Daily);
    let due = task.due();
    let timed = matches!(due, Due::At(_));
    let start = due.moment().unwrap_or(now);
    let anchor = task.anchor.or(due.day().map(|d| d.d));
    let ahead = |m: Moment| if timed { m > now } else { m.day > now.day };
    let weekend = |m: Moment| m.day.weekday() == 0 || m.day.weekday() == 6;
    let mut d = start;
    let mut months = 0;
    loop {
        d = match repeat {
            Repeat::Monthly => {
                months += 1;
                Moment { day: start.day.add_months(months, anchor), ..start }
            }
            Repeat::Weekly => Moment { day: d.day.add_days(7), ..d },
            _ => Moment { day: d.day.add_days(1), ..d },
        };
        if ahead(d) && !(repeat == Repeat::Weekdays && weekend(d)) {
            break;
        }
    }
    if timed {
        Due::At(d)
    } else {
        Due::Day(d.day)
    }
}

pub fn overdue(task: &Task, now: Moment) -> bool {
    match task.due() {
        Due::None => false,
        Due::Day(d) => d < now.day,
        Due::At(m) => m <= now,
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Section {
    Overdue,
    Today,
    Tomorrow,
    Week,
    Later,
    None,
}

pub fn section_of(task: &Task, now: Moment) -> Section {
    let Some(day) = task.due().day() else { return Section::None };
    if overdue(task, now) {
        Section::Overdue
    } else if day == now.day {
        Section::Today
    } else if day == now.day.add_days(1) {
        Section::Tomorrow
    } else if day <= now.day.add_days(7) {
        Section::Week
    } else {
        Section::Later
    }
}

/// high, medium, none, low
fn rank(task: &Task) -> u8 {
    [3, 1, 2, 4][usize::from(task.priority().min(3))]
}

/// The list as it is shown: by section; what is late or today's by priority then time, what is further off by time
/// then priority; ties keep the order they were added in. Returns (index, section) pairs.
pub fn arrange(list: &[Task], now: Moment) -> Vec<(usize, Section)> {
    // a day with no time comes after that day's timed tasks
    let when = |t: &Task| match t.due() {
        Due::None => (0, 0),
        Due::Day(d) => (d.days(), 1440),
        Due::At(m) => (m.day.days(), m.min),
    };
    let mut out: Vec<(usize, Section)> = list.iter().enumerate().map(|(i, t)| (i, section_of(t, now))).collect();
    out.sort_by(|&(ia, sa), &(ib, sb)| {
        let (a, b) = (&list[ia], &list[ib]);
        let by_rank = rank(a).cmp(&rank(b));
        let by_time = when(a).cmp(&when(b));
        let first = matches!(sa, Section::Overdue | Section::Today | Section::None);
        sa.cmp(&sb).then(if first { by_rank.then(by_time) } else { by_time.then(by_rank) }).then(ia.cmp(&ib))
    });
    out
}

/// the timed tasks whose moment has come and have not been said
pub fn to_alert(list: &[Task], now: Moment) -> Vec<usize> {
    list.iter()
        .enumerate()
        .filter(|(_, t)| !t.done && matches!(t.due(), Due::At(m) if m <= now) && t.alerted.as_deref() != Some(t.due.as_deref().unwrap_or("")))
        .map(|(i, _)| i)
        .collect()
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
        p("ហៅ​ទូរស័ព្ទ ថ្ងៃនេះ", "ហៅ​ទូរស័ព្ទ", "2026-12-15", 0, "");
    }

    #[test]
    fn leaves_look_alikes_in_the_title() {
        p("Buy Sunday roast", "Buy Sunday roast", "", 0, "");
        p("March to the office", "March to the office", "", 0, "");
        p("look at 5 houses", "look at 5 houses", "", 0, "");
        p("Read \"May 5\" article today", "Read May 5 article", "2026-12-15", 0, "");
        p("tomorrow", "tomorrow", "", 0, "");
        p("ទិញអង្ករ", "ទិញអង្ករ", "", 0, "");
    }

    fn task(content: &str, due: &str, priority: u8, repeat: &str) -> Task {
        let mut t = Task::new(content.into());
        t.due = (!due.is_empty()).then(|| due.into());
        t.priority = (priority > 0).then_some(priority);
        t.repeat = (!repeat.is_empty()).then(|| repeat.into());
        t
    }

    #[test]
    fn repeats_land_ahead() {
        let at = |s| Moment::parse(s).unwrap();
        let mut monthly = task("rent", "2027-01-31", 0, "monthly");
        monthly.anchor = Some(31);
        assert_eq!(next_due(&monthly, at("2027-01-31T12:00")).to_string(), "2027-02-28");
        monthly.due = Some("2027-02-28".into());
        assert_eq!(next_due(&monthly, at("2027-02-28T12:00")).to_string(), "2027-03-31");
        let weekdays = task("standup", "2026-12-18T09:00", 0, "weekdays");
        assert_eq!(next_due(&weekdays, at("2026-12-18T09:30")).to_string(), "2026-12-21T09:00");
        let daily = task("gym", "2026-12-10", 0, "daily");
        assert_eq!(next_due(&daily, now()).to_string(), "2026-12-16");
    }

    #[test]
    fn editing_reads_back_the_same() {
        for t in [
            task("call Dara", "2026-12-16T17:00", 1, ""),
            task("Buy Sunday roast", "", 0, ""),
            task("gym", "2026-12-15", 0, "daily"),
            task("fix today's bug", "2026-12-18", 0, ""),
        ] {
            let back = parse(&compose(&t, now()), now());
            assert_eq!(
                (back.title.as_str(), back.due.as_str(), back.priority, back.repeat.as_str()),
                (t.content.as_str(), t.due.as_deref().unwrap_or(""), t.priority(), t.repeat.as_deref().unwrap_or(""))
            );
        }
    }

    #[test]
    fn orders_by_section_then_priority_or_time() {
        let list = [
            task("someday", "", 0, ""),
            task("later", "2027-02-01", 0, ""),
            task("today low", "2026-12-15", 3, ""),
            task("today high", "2026-12-15T15:00", 1, ""),
            task("late", "2026-12-14", 0, ""),
            task("tomorrow", "2026-12-16", 0, ""),
            task("this week", "2026-12-19", 0, ""),
            task("today plain", "2026-12-15T11:00", 0, ""),
        ];
        let got: Vec<String> = arrange(&list, now()).iter().map(|&(i, s)| format!("{s:?}:{}", list[i].content)).collect();
        assert_eq!(
            got,
            [
                "Overdue:late", "Today:today high", "Today:today plain", "Today:today low", "Tomorrow:tomorrow",
                "Week:this week", "Later:later", "None:someday"
            ]
        );
    }

    #[test]
    fn alerts_a_timed_task_once() {
        let mut said = task("c", "2026-12-15T09:00", 0, "");
        said.alerted = Some("2026-12-15T09:00".into());
        let mut done = task("d", "2026-12-15T09:00", 0, "");
        done.done = true;
        let list = [task("a", "2026-12-15T09:59", 0, ""), task("b", "2026-12-15T10:01", 0, ""), said, done, task("e", "2026-12-14", 0, "")];
        assert_eq!(to_alert(&list, now()), [0]);
    }
}
