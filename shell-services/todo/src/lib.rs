//! The KOOMPI to-do list: tasks kept on this computer in todo.json, lines read for their date, time, priority and
//! repeat, the order they are shown in, and what a tick, a put-off or an edit does. `koompi-todo` is the one writer the
//! island, the assistant's tool and the reminder daemon go through.

pub mod order;
pub mod rules;
pub mod store;
pub mod task;
pub mod time;

use order::Section;
use rules::Parsed;
use serde::Serialize;
use task::{Due, Task};
use time::Moment;

pub fn from_parsed(read: &Parsed) -> Task {
    let mut task = Task::new(read.title.clone());
    task.set_due(Due::parse(&read.due));
    task.priority = (read.priority > 0).then_some(read.priority);
    task.repeat = (!read.repeat.is_empty()).then(|| read.repeat.clone());
    if read.repeat == "monthly" {
        task.anchor = task.due().day().map(|d| d.d);
    }
    task
}

fn find(list: &[Task], id: &str) -> Option<usize> {
    list.iter().position(|t| t.id.as_deref() == Some(id))
}

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("no task with id {0}")]
    NoTask(String),
    #[error("a task needs some words")]
    Empty,
    #[error("{0}")]
    Io(#[from] std::io::Error),
}

pub type Result<T> = std::result::Result<T, Error>;

pub fn add(list: &mut Vec<Task>, line: &str, now: Moment) -> usize {
    list.push(from_parsed(&rules::parse(line, now)));
    list.len() - 1
}

/// A new line for a task: its words, date, priority and repeat as read; whether it is done stays.
pub fn edit(list: &mut [Task], id: &str, line: &str, now: Moment) -> Result<usize> {
    let i = find(list, id).ok_or_else(|| Error::NoTask(id.into()))?;
    let mut task = from_parsed(&rules::parse(line, now));
    let old = &mut list[i];
    task.id = old.id.take();
    task.done = old.done;
    task.done_at = old.done_at.take();
    task.after = old.after.take();
    task.extra = std::mem::take(&mut old.extra);
    // the same due: a notice already sent is not sent again, and a monthly task keeps the day it keeps to
    if task.due == old.due {
        task.alerted = old.alerted.take();
        if task.repeat == old.repeat {
            task.anchor = old.anchor.or(task.anchor);
        }
    }
    list[i] = task;
    Ok(i)
}

/// Ticks a task. A repeating one comes back at once, on its next day.
pub fn done(list: &mut Vec<Task>, id: &str, now: Moment) -> Result<usize> {
    let i = find(list, id).ok_or_else(|| Error::NoTask(id.into()))?;
    if list[i].done {
        return Ok(i);
    }
    list[i].done = true;
    list[i].done_at = Some(now.to_string());
    if list[i].repeat().is_some() && list[i].due() != Due::None {
        let mut next = list[i].clone();
        next.id = None;
        next.done = false;
        next.done_at = None;
        next.alerted = None;
        next.after = list[i].due.clone();
        next.set_due(order::next_due(&list[i], now));
        list.push(next);
    }
    Ok(i)
}

/// Unticks a task, and takes back the repeat its tick made.
pub fn undone(list: &mut Vec<Task>, id: &str) -> Result<usize> {
    let i = find(list, id).ok_or_else(|| Error::NoTask(id.into()))?;
    list[i].done = false;
    list[i].done_at = None;
    let (content, due) = (list[i].content.clone(), list[i].due.clone());
    if list[i].repeat().is_some() && due.is_some() {
        if let Some(made) = list.iter().position(|t| !t.done && t.after == due && t.content == content) {
            list.remove(made);
            return Ok(find(list, id).unwrap_or(i));
        }
    }
    Ok(i)
}

/// A day later than it was due, or than today when that is later; the time stays.
pub fn postpone(list: &mut [Task], id: &str, now: Moment) -> Result<usize> {
    let i = find(list, id).ok_or_else(|| Error::NoTask(id.into()))?;
    let due = list[i].due();
    let from = due.day().filter(|d| *d > now.day).unwrap_or(now.day).add_days(1);
    list[i].set_due(match due {
        Due::At(m) => Due::At(Moment { day: from, ..m }),
        _ => Due::Day(from),
    });
    list[i].alerted = None;
    Ok(i)
}

pub fn set_priority(list: &mut [Task], id: &str, priority: u8) -> Result<usize> {
    let i = find(list, id).ok_or_else(|| Error::NoTask(id.into()))?;
    list[i].priority = (1..=3).contains(&priority).then_some(priority);
    Ok(i)
}

/// Removes tasks and returns them with where they were, oldest place first, for `restore`.
pub fn remove(list: &mut Vec<Task>, ids: &[String]) -> Vec<(usize, Task)> {
    let mut out: Vec<(usize, Task)> = list.iter().cloned().enumerate().filter(|(_, t)| ids.iter().any(|id| t.id.as_ref() == Some(id))).collect();
    list.retain(|t| !ids.iter().any(|id| t.id.as_ref() == Some(id)));
    out.sort_by_key(|(i, _)| *i);
    out
}

/// Puts removed tasks back where they were.
pub fn restore(list: &mut Vec<Task>, removed: Vec<(usize, Task)>) {
    for (i, task) in removed {
        if task.id.as_ref().is_some_and(|id| find(list, id).is_some()) {
            continue;
        }
        list.insert(i.min(list.len()), task);
    }
}

/// One task as the island and the assistant read it.
#[derive(Serialize)]
pub struct Row<'a> {
    pub id: &'a str,
    pub content: &'a str,
    pub done: bool,
    pub due: &'a str,
    pub priority: u8,
    pub repeat: &'a str,
    pub section: Section,
    /// when it was ticked, "yyyy-mm-ddThh:mm", empty while open
    pub done_at: &'a str,
    /// the line that edits it: it reads back to this task
    pub line: String,
}

pub fn rows(list: &[Task], now: Moment) -> Vec<Row<'_>> {
    order::arrange(list, now)
        .into_iter()
        .map(|(i, section)| {
            let t = &list[i];
            Row {
                id: t.id.as_deref().unwrap_or(""),
                content: &t.content,
                done: t.done,
                due: t.due.as_deref().unwrap_or(""),
                priority: t.priority(),
                repeat: t.repeat.as_deref().unwrap_or(""),
                section,
                done_at: t.done_at.as_deref().unwrap_or(""),
                line: rules::compose(t, now),
            }
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn now() -> Moment {
        Moment::parse("2026-12-15T10:00").unwrap()
    }

    fn with_ids(lines: &[&str]) -> Vec<Task> {
        let mut list = Vec::new();
        for (n, line) in lines.iter().enumerate() {
            let i = add(&mut list, line, now());
            list[i].id = Some(format!("t{n}"));
        }
        list
    }

    #[test]
    fn a_tick_brings_a_repeat_back_and_an_untick_takes_it_away() {
        let mut list = with_ids(&["standup every weekday at 9:00"]);
        done(&mut list, "t0", now()).unwrap();
        assert_eq!(list[0].done_at.as_deref(), Some("2026-12-15T10:00"));
        assert_eq!(list.len(), 2);
        assert_eq!(list[1].done_at, None);
        assert_eq!(list[1].due.as_deref(), Some("2026-12-17T09:00"));
        assert!(!list[1].done && list[0].done);
        undone(&mut list, "t0").unwrap();
        assert_eq!(list.len(), 1);
        assert!(!list[0].done && list[0].done_at.is_none());
    }

    #[test]
    fn postpone_keeps_the_time_and_moves_from_today_at_least() {
        let mut list = with_ids(&["late thing 2026-12-01 9am", "plain"]);
        postpone(&mut list, "t0", now()).unwrap();
        assert_eq!(list[0].due.as_deref(), Some("2026-12-16T09:00"));
        postpone(&mut list, "t0", now()).unwrap();
        assert_eq!(list[0].due.as_deref(), Some("2026-12-17T09:00"));
        postpone(&mut list, "t1", now()).unwrap();
        assert_eq!(list[1].due.as_deref(), Some("2026-12-16"));
    }

    #[test]
    fn remove_and_restore_put_tasks_back_in_place() {
        let mut list = with_ids(&["a", "b", "c", "d"]);
        let gone = remove(&mut list, &["t1".into(), "t3".into()]);
        assert_eq!(list.iter().map(|t| t.content.as_str()).collect::<Vec<_>>(), ["a", "c"]);
        restore(&mut list, gone);
        assert_eq!(list.iter().map(|t| t.content.as_str()).collect::<Vec<_>>(), ["a", "b", "c", "d"]);
    }

    #[test]
    fn edit_keeps_id_and_done_and_unknown_fields() {
        let mut list = with_ids(&["old"]);
        list[0].done = true;
        list[0].extra.insert("note".into(), serde_json::json!("kept"));
        edit(&mut list, "t0", "new fri p1", now()).unwrap();
        assert_eq!((list[0].content.as_str(), list[0].due.as_deref(), list[0].priority, list[0].done), ("new", Some("2026-12-18"), Some(1), true));
        assert_eq!(list[0].id.as_deref(), Some("t0"));
        assert_eq!(list[0].extra["note"], "kept");
    }

    #[test]
    fn an_edit_that_keeps_the_due_keeps_the_notice_and_the_day_of_the_month() {
        let mut list = with_ids(&["rent monthly 2026-12-31"]);
        list[0].alerted = list[0].due.clone();
        done(&mut list, "t0", now()).unwrap();
        let next = list[1].id.get_or_insert("t1".into()).clone();
        assert_eq!((list[1].due.as_deref(), list[1].anchor), (Some("2027-01-31"), Some(31)));
        list[1].due = Some("2027-02-28".into());
        list[1].alerted = list[1].due.clone();
        let line = rules::compose(&list[1], now());
        edit(&mut list, &next, &format!("{line} !!"), now()).unwrap();
        assert_eq!((list[1].anchor, list[1].alerted.as_deref(), list[1].priority), (Some(31), Some("2027-02-28"), Some(1)));
        edit(&mut list, "t0", "rent monthly 2026-12-30", now()).unwrap();
        assert_eq!((list[0].anchor, list[0].alerted.as_deref()), (Some(30), None));
    }

    #[test]
    fn reads_the_shells_old_file() {
        let list: Vec<Task> = serde_json::from_str(r#"[{"content":"Pay the bill","done":false},{"content":"x","done":true}]"#).unwrap();
        assert_eq!(list.len(), 2);
        assert_eq!(serde_json::to_string(&list[0]).unwrap(), r#"{"content":"Pay the bill","done":false}"#);
    }
}
