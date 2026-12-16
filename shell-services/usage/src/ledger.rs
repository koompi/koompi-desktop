//! Focus time per local day and window class, and what is published from it.

use std::collections::{BTreeMap, HashMap};

use crate::day::{Calendar, Day};

/// Days kept on disk and in memory, today included.
pub const DAYS_KEPT: i64 = 35;
/// Days the published `days` and `week` cover, today included.
pub const WEEK: i64 = 7;
/// Days `ranking` weighs, today included.
pub const RANKED_DAYS: i64 = 14;
/// Below this much weighted focus a class is not ranked: a dialog that held focus for a
/// moment is not an app anyone uses.
pub const RANK_FLOOR_SECS: u64 = 60;
pub const RANKED_MAX: usize = 24;

/// Milliseconds of focus, per day and class.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct Ledger {
    pub days: BTreeMap<Day, HashMap<String, u64>>,
}

/// One class and its focus time.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Spent {
    pub class: String,
    pub seconds: u64,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UsageState {
    /// The day `today` is for.
    pub day: Day,
    /// Today's classes, most first.
    pub today: Vec<Spent>,
    /// The last [`WEEK`] days' totals, oldest first, ending with today.
    pub days: Vec<(Day, u64)>,
    /// The last [`WEEK`] days per class, most first.
    pub week: Vec<Spent>,
    /// Classes by recency-weighted focus over [`RANKED_DAYS`], most first.
    pub ranking: Vec<String>,
}

impl Ledger {
    pub fn add(&mut self, day: Day, class: &str, ms: u64) {
        if ms == 0 || class.is_empty() {
            return;
        }
        let classes = self.days.entry(day).or_default();
        match classes.get_mut(class) {
            Some(total) => *total += ms,
            None => {
                classes.insert(class.to_owned(), ms);
            }
        }
    }

    /// Credits `from..to` (wall-clock Unix ms) to `class`, split at every midnight it
    /// crosses, so the minutes before midnight stay with the day they were spent on.
    pub fn credit(&mut self, class: &str, from: i64, to: i64, calendar: &dyn Calendar) {
        let mut at = from;
        while at < to {
            let second = at.div_euclid(1000);
            let midnight = calendar.next_midnight(second).saturating_mul(1000);
            let end = if midnight > at { midnight.min(to) } else { to };
            self.add(calendar.day(second), class, (end - at) as u64);
            at = end;
        }
    }

    /// Drops every day older than [`DAYS_KEPT`] counted back from `today`. True if any went.
    pub fn prune(&mut self, today: Day) -> bool {
        let before = self.days.len();
        let first = today.back(DAYS_KEPT - 1);
        self.days.retain(|day, _| *day >= first);
        self.days.len() != before
    }

    fn day_ms(&self, day: Day) -> u64 {
        self.days.get(&day).map_or(0, |classes| classes.values().sum())
    }

    fn per_class(&self, today: Day, span: i64, weight: impl Fn(i64) -> u64) -> HashMap<&str, u64> {
        let mut sums: HashMap<&str, u64> = HashMap::new();
        for (day, classes) in self.days.range(today.back(span - 1)..=today) {
            let w = weight(today.0 - day.0);
            for (class, ms) in classes {
                *sums.entry(class.as_str()).or_default() += ms * w;
            }
        }
        sums
    }

    pub fn snapshot(&self, today: Day) -> UsageState {
        let today_list = self.days.get(&today).map(|classes| {
            sorted(classes.iter().map(|(class, ms)| (class.as_str(), *ms)))
        });
        let ranked = self.per_class(today, RANKED_DAYS, rank_weight);
        let mut ranking: Vec<(&str, u64)> = ranked
            .into_iter()
            .filter(|(_, ms)| *ms / 1000 >= RANK_FLOOR_SECS)
            .collect();
        order(&mut ranking);
        UsageState {
            day: today,
            today: today_list.unwrap_or_default(),
            days: (0..WEEK)
                .rev()
                .map(|back| {
                    let day = today.back(back);
                    (day, self.day_ms(day) / 1000)
                })
                .collect(),
            week: sorted(self.per_class(today, WEEK, |_| 1).into_iter()),
            ranking: ranking
                .into_iter()
                .take(RANKED_MAX)
                .map(|(class, _)| class.to_owned())
                .collect(),
        }
    }
}

/// `LaunchpadUsage.score`'s steps: today four times, this week twice, the week before once.
pub fn rank_weight(age_days: i64) -> u64 {
    match age_days {
        0 => 4,
        1..=6 => 2,
        _ => 1,
    }
}

fn order(list: &mut [(&str, u64)]) {
    list.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(b.0)));
}

/// Most first, ties by name; whole seconds, and a class under one second is left out.
fn sorted<'a>(spent: impl Iterator<Item = (&'a str, u64)>) -> Vec<Spent> {
    let mut list: Vec<(&str, u64)> = spent.filter(|(_, ms)| *ms >= 1000).collect();
    order(&mut list);
    list.into_iter()
        .map(|(class, ms)| Spent {
            class: class.to_owned(),
            seconds: ms / 1000,
        })
        .collect()
}
