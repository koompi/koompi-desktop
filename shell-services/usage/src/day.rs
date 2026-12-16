//! Local calendar days with no time-zone database: the C library's `localtime_r` and
//! `mktime` say where a day starts, and everything after is civil arithmetic.

use std::fmt;

/// A calendar day, counted in days since 1970-01-01.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Day(pub i64);

impl Day {
    pub fn from_civil(y: i64, m: u32, d: u32) -> Day {
        // H. Hinnant's days_from_civil
        let y = y - i64::from(m <= 2);
        let era = y.div_euclid(400);
        let yoe = y - era * 400;
        let mp = i64::from((m + 9) % 12);
        let doy = (153 * mp + 2) / 5 + i64::from(d) - 1;
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        Day(era * 146_097 + doe - 719_468)
    }

    pub fn civil(self) -> (i64, u32, u32) {
        let z = self.0 + 719_468;
        let era = z.div_euclid(146_097);
        let doe = z - era * 146_097;
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        let mp = (5 * doy + 2) / 153;
        let d = (doy - (153 * mp + 2) / 5 + 1) as u32;
        let m = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
        (yoe + era * 400 + i64::from(m <= 2), m, d)
    }

    pub fn back(self, days: i64) -> Day {
        Day(self.0 - days)
    }

    /// `yyyy-mm-dd`, and nothing else.
    pub fn parse(s: &str) -> Option<Day> {
        let b = s.as_bytes();
        if b.len() != 10 || b[4] != b'-' || b[7] != b'-' {
            return None;
        }
        let (y, m, d): (i64, u32, u32) =
            (s[..4].parse().ok()?, s[5..7].parse().ok()?, s[8..10].parse().ok()?);
        let day = Day::from_civil(y, m, d);
        (day.civil() == (y, m, d)).then_some(day)
    }
}

impl fmt::Display for Day {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let (y, m, d) = self.civil();
        write!(f, "{y:04}-{m:02}-{d:02}")
    }
}

/// Where days begin. The service uses [`Local`]; tests use a fixed offset so a midnight
/// is where the test put it.
pub trait Calendar: Send + Sync {
    /// The day a Unix second falls on.
    fn day(&self, unix: i64) -> Day;
    /// The first Unix second of the day after the one `unix` falls on.
    fn next_midnight(&self, unix: i64) -> i64;
}

/// The wall clock's own zone, as `TZ` and `/etc/localtime` say.
pub struct Local;

impl Calendar for Local {
    fn day(&self, unix: i64) -> Day {
        let tm = local(unix);
        Day::from_civil(i64::from(tm.tm_year) + 1900, (tm.tm_mon + 1) as u32, tm.tm_mday as u32)
    }

    fn next_midnight(&self, unix: i64) -> i64 {
        let mut tm = local(unix);
        tm.tm_mday += 1;
        (tm.tm_hour, tm.tm_min, tm.tm_sec, tm.tm_isdst) = (0, 0, 0, -1);
        // SAFETY: mktime normalises the out-of-range day in a tm this function owns
        let next = unsafe { libc::mktime(&mut tm) } as i64;
        // a zone whose day starts with a skipped hour still moves forward
        if next > unix {
            next
        } else {
            unix + 86_400
        }
    }
}

fn local(unix: i64) -> libc::tm {
    let t = unix as libc::time_t;
    // SAFETY: localtime_r with a zeroed out-parameter on this thread's stack
    unsafe {
        let mut tm: libc::tm = std::mem::zeroed();
        libc::localtime_r(&t, &mut tm);
        tm
    }
}

/// A zone a fixed number of seconds east of UTC.
pub struct Fixed(pub i64);

impl Calendar for Fixed {
    fn day(&self, unix: i64) -> Day {
        Day((unix + self.0).div_euclid(86_400))
    }

    fn next_midnight(&self, unix: i64) -> i64 {
        (self.day(unix).0 + 1) * 86_400 - self.0
    }
}
