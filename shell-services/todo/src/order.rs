//! The order the list is shown in, when a repeating task comes back, and which tasks are due a notice.

use crate::task::{Due, Repeat, Task};
use crate::time::Moment;
use serde::{Deserialize, Serialize};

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
