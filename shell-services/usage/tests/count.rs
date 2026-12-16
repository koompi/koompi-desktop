//! Counting: what is credited, what is a gap, where midnight falls, what is kept and how
//! classes rank. Clocks are injected, so nothing here waits.

use koompi_usage::ledger::{rank_weight, DAYS_KEPT};
use koompi_usage::{Calendar, Day, Fixed, Ledger, Meter, Stamp};

/// UTC+7, the founder's zone; 2026-12-17 00:00 local is 2026-12-16 17:00 UTC.
const CAL: Fixed = Fixed(7 * 3600);
const DEC_17: i64 = 1_797_440_400;

fn day(s: &str) -> Day {
    Day::parse(s).unwrap()
}

fn at(mono_s: u64, wall_s: i64) -> Stamp {
    Stamp {
        mono_ms: mono_s * 1000,
        wall_ms: wall_s * 1000,
    }
}

/// A meter focused on `class` from (0, `start`), with a ledger.
fn focused(class: &str, start: i64) -> (Meter, Ledger) {
    let (mut meter, mut ledger) = (Meter::default(), Ledger::default());
    meter.settle(at(0, start), &mut ledger, &CAL);
    meter.set_focus(Some(class.into()));
    (meter, ledger)
}

fn seconds(ledger: &Ledger, on: &str, class: &str) -> u64 {
    ledger.days.get(&day(on)).and_then(|c| c.get(class)).copied().unwrap_or(0) / 1000
}

#[test]
fn the_calendar_puts_midnight_where_the_zone_does() {
    assert_eq!(CAL.day(DEC_17), day("2026-12-17"));
    assert_eq!(CAL.day(DEC_17 - 1), day("2026-12-16"));
    assert_eq!(CAL.next_midnight(DEC_17 - 1), DEC_17);
    assert_eq!(CAL.next_midnight(DEC_17), DEC_17 + 86_400);
    assert_eq!(day("2026-12-17").to_string(), "2026-12-17");
    assert_eq!(Day::parse("2026-02-30"), None);
    assert_eq!(Day::parse("2026-1-07"), None);
}

#[test]
fn focus_accumulates_per_class_across_ticks_and_switches() {
    let start = DEC_17 + 9 * 3600;
    let (mut meter, mut ledger) = focused("kitty", start);
    for n in 1..=6 {
        meter.settle(at(10 * n, start + 10 * n as i64), &mut ledger, &CAL);
    }
    meter.set_focus(Some("firefox".into()));
    meter.settle(at(90, start + 90), &mut ledger, &CAL);
    meter.set_focus(None);
    meter.settle(at(500, start + 500), &mut ledger, &CAL);
    assert_eq!(seconds(&ledger, "2026-12-17", "kitty"), 60);
    assert_eq!(seconds(&ledger, "2026-12-17", "firefox"), 30);
    assert_eq!(ledger.days[&day("2026-12-17")].len(), 2, "nothing focused counts for no one");
}

#[test]
fn idle_and_locked_are_not_counted_and_coming_back_is() {
    let start = DEC_17 + 3600;
    let (mut meter, mut ledger) = focused("kitty", start);
    meter.settle(at(30, start + 30), &mut ledger, &CAL);
    meter.set_presence(true, false);
    assert_eq!(meter.counting(), None);
    meter.settle(at(300, start + 300), &mut ledger, &CAL);
    meter.set_presence(false, true);
    meter.settle(at(600, start + 600), &mut ledger, &CAL);
    meter.set_presence(false, false);
    assert_eq!(meter.counting(), Some("kitty"));
    meter.settle(at(610, start + 610), &mut ledger, &CAL);
    assert_eq!(seconds(&ledger, "2026-12-17", "kitty"), 40);
}

#[test]
fn a_suspend_is_a_gap_not_usage() {
    let start = DEC_17 + 3600;
    let (mut meter, mut ledger) = focused("kitty", start);
    meter.settle(at(10, start + 10), &mut ledger, &CAL);
    // the lid shut with kitty focused: 8 h of wall clock, 4 s of monotonic
    let woke = start + 10 + 8 * 3600;
    assert!(!meter.settle(at(14, woke), &mut ledger, &CAL), "the sleep was credited");
    meter.settle(at(24, woke + 10), &mut ledger, &CAL);
    assert_eq!(seconds(&ledger, "2026-12-17", "kitty"), 20);

    // the clock set back is no credit either, and not a negative one
    assert!(!meter.settle(at(34, woke - 3600), &mut ledger, &CAL));
    assert_eq!(seconds(&ledger, "2026-12-17", "kitty"), 20);
}

#[test]
fn a_stretch_over_midnight_is_split_between_the_two_days() {
    let start = DEC_17 - 4;
    let (mut meter, mut ledger) = focused("kitty", start);
    meter.settle(at(10, start + 10), &mut ledger, &CAL);
    assert_eq!(seconds(&ledger, "2026-12-16", "kitty"), 4);
    assert_eq!(seconds(&ledger, "2026-12-17", "kitty"), 6);

    let today = ledger.snapshot(day("2026-12-17"));
    assert_eq!(today.day, day("2026-12-17"));
    assert_eq!(today.today[0].seconds, 6, "today rolled at midnight");
    let days: Vec<u64> = today.days.iter().map(|(_, s)| *s).collect();
    assert_eq!(days, [0, 0, 0, 0, 0, 4, 6]);
    assert_eq!(today.days[6].0, day("2026-12-17"));
}

#[test]
fn days_older_than_thirty_five_are_dropped() {
    let mut ledger = Ledger::default();
    let today = day("2026-12-17");
    for back in 0..40 {
        ledger.add(today.back(back), "kitty", 60_000);
    }
    assert!(ledger.prune(today));
    assert_eq!(ledger.days.len() as i64, DAYS_KEPT);
    assert_eq!(*ledger.days.keys().next().unwrap(), today.back(DAYS_KEPT - 1));
    assert!(!ledger.prune(today), "a second prune has nothing to drop");
}

#[test]
fn the_snapshot_sorts_today_and_the_week_most_first() {
    let today = day("2026-12-17");
    let mut ledger = Ledger::default();
    ledger.add(today, "kitty", 600_000);
    ledger.add(today, "firefox", 1_200_000);
    ledger.add(today, "blip", 400);
    ledger.add(today.back(3), "kitty", 1_200_000);
    ledger.add(today.back(7), "telegram", 9_000_000);
    let state = ledger.snapshot(today);
    let names = |list: &[koompi_usage::Spent]| list.iter().map(|s| s.class.clone()).collect::<Vec<_>>();
    assert_eq!(names(&state.today), ["firefox", "kitty"], "under a second is left out");
    assert_eq!(names(&state.week), ["kitty", "firefox"], "eight days back is not this week");
    assert_eq!(state.week[0].seconds, 1800);
    assert_eq!(state.days.len(), 7);
    assert_eq!(state.days[3], (today.back(3), 1200));
}

#[test]
fn ranking_weighs_today_most_and_forgets_after_fourteen_days() {
    assert_eq!((rank_weight(0), rank_weight(3), rank_weight(10)), (4, 2, 1));
    let today = day("2026-12-17");
    let mut ledger = Ledger::default();
    // 1 h last week weighs 1 h; 20 min today weighs 80 min; 50 min three days ago weighs 100
    ledger.add(today.back(9), "old", 3_600_000);
    ledger.add(today, "new", 1_200_000);
    ledger.add(today.back(3), "mid", 3_000_000);
    ledger.add(today.back(20), "gone", 99_000_000);
    ledger.add(today, "dialog", 10_000);
    let ranking = ledger.snapshot(today).ranking;
    assert_eq!(ranking, ["mid", "new", "old"]);
}
