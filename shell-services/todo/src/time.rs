//! Local calendar days and minutes, with no time-zone database: "now" comes from the C library's `localtime_r`, and
//! everything after is plain civil arithmetic on what the wall clock says.

use std::fmt;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Day {
    pub y: i32,
    pub m: u32,
    pub d: u32,
}

/// A wall-clock moment, to the minute.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Moment {
    pub day: Day,
    pub min: u32,
}

pub fn days_in_month(y: i32, m: u32) -> u32 {
    match m {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        _ if (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 => 29,
        _ => 28,
    }
}

impl Day {
    pub fn new(y: i32, m: u32, d: u32) -> Option<Day> {
        ((1..=12).contains(&m) && d >= 1 && d <= days_in_month(y, m)).then_some(Day { y, m, d })
    }

    /// Days since 1970-01-01 (H. Hinnant's days_from_civil).
    pub fn days(self) -> i64 {
        let y = i64::from(self.y) - i64::from(self.m <= 2);
        let era = y.div_euclid(400);
        let yoe = y - era * 400;
        let mp = i64::from((self.m + 9) % 12);
        let doy = (153 * mp + 2) / 5 + i64::from(self.d) - 1;
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        era * 146_097 + doe - 719_468
    }

    pub fn from_days(z: i64) -> Day {
        let z = z + 719_468;
        let era = z.div_euclid(146_097);
        let doe = z - era * 146_097;
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        let mp = (5 * doy + 2) / 153;
        let d = (doy - (153 * mp + 2) / 5 + 1) as u32;
        let m = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
        Day { y: (yoe + era * 400 + i64::from(m <= 2)) as i32, m, d }
    }

    /// 0 is Sunday.
    pub fn weekday(self) -> u32 {
        (self.days() + 4).rem_euclid(7) as u32
    }

    pub fn add_days(self, n: i64) -> Day {
        Day::from_days(self.days() + n)
    }

    /// The same day `n` months on, or that month's last day; `anchor` keeps a 31st from sliding to the 28th for good.
    pub fn add_months(self, n: i32, anchor: Option<u32>) -> Day {
        let total = self.y * 12 + self.m as i32 - 1 + n;
        let (y, m) = (total.div_euclid(12), total.rem_euclid(12) as u32 + 1);
        Day { y, m, d: anchor.unwrap_or(self.d).min(days_in_month(y, m)) }
    }

    pub fn parse(s: &str) -> Option<Day> {
        let b = s.as_bytes();
        if b.len() != 10 || b[4] != b'-' || b[7] != b'-' {
            return None;
        }
        Day::new(s[..4].parse().ok()?, s[5..7].parse().ok()?, s[8..10].parse().ok()?)
    }
}

impl fmt::Display for Day {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:04}-{:02}-{:02}", self.y, self.m, self.d)
    }
}

impl Moment {
    pub fn at(day: Day, h: u32, m: u32) -> Moment {
        Moment { day, min: h * 60 + m }
    }

    pub fn add_minutes(self, n: i64) -> Moment {
        let total = self.day.days() * 1440 + i64::from(self.min) + n;
        Moment { day: Day::from_days(total.div_euclid(1440)), min: total.rem_euclid(1440) as u32 }
    }

    pub fn hour(self) -> u32 {
        self.min / 60
    }

    pub fn parse(s: &str) -> Option<Moment> {
        let (day, time) = s.split_once('T')?;
        let (h, m) = time.split_once(':')?;
        let (h, m): (u32, u32) = (h.parse().ok()?, m.parse().ok()?);
        (h < 24 && m < 60 && time.len() == 5).then_some(Moment::at(Day::parse(day)?, h, m))
    }
}

impl fmt::Display for Moment {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}T{:02}:{:02}", self.day, self.min / 60, self.min % 60)
    }
}

/// The wall clock now. `KOOMPI_TODO_NOW` (yyyy-mm-ddThh:mm) pins it, for tests.
pub fn now() -> Moment {
    if let Some(pinned) = std::env::var("KOOMPI_TODO_NOW").ok().and_then(|s| Moment::parse(&s)) {
        return pinned;
    }
    // SAFETY: time(NULL) and localtime_r with a zeroed out-parameter on this thread's stack
    unsafe {
        let t = libc::time(std::ptr::null_mut());
        let mut tm: libc::tm = std::mem::zeroed();
        libc::localtime_r(&t, &mut tm);
        Moment::at(Day { y: tm.tm_year + 1900, m: (tm.tm_mon + 1) as u32, d: tm.tm_mday as u32 }, tm.tm_hour as u32, tm.tm_min as u32)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn civil_round_trip() {
        for z in -800_000..800_000 {
            assert_eq!(Day::from_days(z).days(), z);
        }
        assert_eq!(Day::new(2026, 12, 15).unwrap().weekday(), 2);
        assert_eq!(Day::new(1970, 1, 1).unwrap().weekday(), 4);
    }

    #[test]
    fn months_keep_their_anchor() {
        let jan31 = Day::new(2027, 1, 31).unwrap();
        assert_eq!(jan31.add_months(1, Some(31)).to_string(), "2027-02-28");
        assert_eq!(Day::new(2027, 2, 28).unwrap().add_months(1, Some(31)).to_string(), "2027-03-31");
        assert_eq!(Day::new(2026, 12, 15).unwrap().add_months(1, None).to_string(), "2027-01-15");
    }
}
