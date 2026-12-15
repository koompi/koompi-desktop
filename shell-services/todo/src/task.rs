//! One task as todo.json keeps it. Fields this version does not know are kept as they were.

use crate::time::{Day, Moment};
use serde::{Deserialize, Serialize};
use std::fmt;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Repeat {
    Daily,
    Weekly,
    Monthly,
    Weekdays,
}

impl Repeat {
    pub fn word(self) -> &'static str {
        match self {
            Repeat::Daily => "daily",
            Repeat::Weekly => "weekly",
            Repeat::Monthly => "monthly",
            Repeat::Weekdays => "weekdays",
        }
    }

    /// what follows "every" for it
    pub fn every(self) -> &'static str {
        match self {
            Repeat::Daily => "day",
            Repeat::Weekly => "week",
            Repeat::Monthly => "month",
            Repeat::Weekdays => "weekday",
        }
    }

    pub fn from_word(word: &str) -> Option<Repeat> {
        [Repeat::Daily, Repeat::Weekly, Repeat::Monthly, Repeat::Weekdays].into_iter().find(|r| r.word() == word)
    }
}

/// When a task is due: never, on a day, or at a moment of a day.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Due {
    None,
    Day(Day),
    At(Moment),
}

impl Due {
    pub fn parse(s: &str) -> Due {
        Moment::parse(s).map(Due::At).or_else(|| Day::parse(s).map(Due::Day)).unwrap_or(Due::None)
    }

    pub fn day(self) -> Option<Day> {
        match self {
            Due::None => None,
            Due::Day(d) => Some(d),
            Due::At(m) => Some(m.day),
        }
    }

    /// the moment it names; a day with no time is the start of that day
    pub fn moment(self) -> Option<Moment> {
        match self {
            Due::None => None,
            Due::Day(d) => Some(Moment { day: d, min: 0 }),
            Due::At(m) => Some(m),
        }
    }

    pub fn map_day(self, f: impl Fn(Day) -> Day) -> Due {
        match self {
            Due::None => Due::None,
            Due::Day(d) => Due::Day(f(d)),
            Due::At(m) => Due::At(Moment { day: f(m.day), ..m }),
        }
    }
}

impl fmt::Display for Due {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Due::None => Ok(()),
            Due::Day(d) => d.fmt(f),
            Due::At(m) => m.fmt(f),
        }
    }
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Task {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    pub content: String,
    #[serde(default, deserialize_with = "lenient::flag")]
    pub done: bool,
    /// "yyyy-mm-dd" or "yyyy-mm-ddThh:mm", local time
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub due: Option<String>,
    /// 1 high, 2 medium, 3 low
    #[serde(default, skip_serializing_if = "Option::is_none", deserialize_with = "lenient::small")]
    pub priority: Option<u8>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub repeat: Option<String>,
    /// the day of the month a monthly task keeps to
    #[serde(default, skip_serializing_if = "Option::is_none", deserialize_with = "lenient::day")]
    pub anchor: Option<u32>,
    /// the due a notice was sent for, so it is sent once
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub alerted: Option<String>,
    /// when it was ticked, so a tick made by mistake can be found and undone that day
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub done_at: Option<String>,
    /// on a repeat a tick made: the due of the task it came from, so unticking takes it back
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub after: Option<String>,
    #[serde(flatten)]
    pub extra: serde_json::Map<String, serde_json::Value>,
}

impl Task {
    pub fn new(content: String) -> Task {
        Task { content, ..Task::default() }
    }

    pub fn due(&self) -> Due {
        self.due.as_deref().map(Due::parse).unwrap_or(Due::None)
    }

    pub fn priority(&self) -> u8 {
        self.priority.unwrap_or(0)
    }

    pub fn repeat(&self) -> Option<Repeat> {
        self.repeat.as_deref().and_then(Repeat::from_word)
    }

    pub fn set_due(&mut self, due: Due) {
        self.due = (due != Due::None).then(|| due.to_string());
    }
}

/// Fields another program may have written oddly (a priority of 7.5, "2" in quotes, a done of 1) are read as the
/// nearest sense, or as unset, so one odd task never makes the whole list unreadable.
mod lenient {
    use serde::{Deserialize, Deserializer};
    use serde_json::Value;

    fn number(v: &Value) -> Option<f64> {
        match v {
            Value::Number(n) => n.as_f64(),
            Value::String(s) => s.trim().parse().ok(),
            _ => None,
        }
    }

    fn within<'de, D: Deserializer<'de>>(d: D, low: f64, high: f64) -> Result<Option<f64>, D::Error> {
        let v = Value::deserialize(d)?;
        Ok(number(&v).map(f64::round).filter(|n| (low..=high).contains(n)))
    }

    /// a priority: 1, 2 or 3; 0 or anything else is none
    pub fn small<'de, D: Deserializer<'de>>(d: D) -> Result<Option<u8>, D::Error> {
        Ok(within(d, 1.0, 3.0)?.map(|n| n as u8))
    }

    /// a day of the month
    pub fn day<'de, D: Deserializer<'de>>(d: D) -> Result<Option<u32>, D::Error> {
        Ok(within(d, 1.0, 31.0)?.map(|n| n as u32))
    }

    pub fn flag<'de, D: Deserializer<'de>>(d: D) -> Result<bool, D::Error> {
        Ok(match Value::deserialize(d)? {
            Value::Bool(b) => b,
            Value::Number(n) => n.as_f64().is_some_and(|n| n != 0.0),
            Value::String(s) => matches!(s.as_str(), "true" | "1" | "yes"),
            _ => false,
        })
    }
}
