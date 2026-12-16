//! What is being counted right now, and the stretch of time since it last changed.
//!
//! Every change and every tick closes the open stretch and credits it to the class that
//! had focus, if anything was being counted. A stretch whose wall clock moved by more than
//! its monotonic clock did is a suspend, or the clock being set: it is a gap, and nothing
//! is credited for it.

use crate::day::Calendar;
use crate::ledger::Ledger;

/// How far the wall clock may run ahead of or behind the monotonic one inside a stretch
/// before the stretch is not believed.
pub const DRIFT_MS: i64 = 2000;

/// One reading of both clocks.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Stamp {
    /// A monotonic clock, which stops while the machine sleeps.
    pub mono_ms: u64,
    /// Wall-clock Unix milliseconds.
    pub wall_ms: i64,
}

#[derive(Debug, Default)]
pub struct Meter {
    focus: Option<String>,
    idle: bool,
    locked: bool,
    since: Option<Stamp>,
}

impl Meter {
    /// The class being counted, if any: a focused window with a class, the session neither
    /// idle nor locked.
    pub fn counting(&self) -> Option<&str> {
        if self.idle || self.locked {
            return None;
        }
        self.focus.as_deref().filter(|class| !class.is_empty())
    }

    /// Closes the open stretch at `now` and credits it. True if anything was credited.
    pub fn settle(&mut self, now: Stamp, ledger: &mut Ledger, calendar: &dyn Calendar) -> bool {
        let since = self.since.replace(now);
        let (Some(since), Some(class)) = (since, self.counting()) else {
            return false;
        };
        let wall = now.wall_ms - since.wall_ms;
        let mono = now.mono_ms.saturating_sub(since.mono_ms) as i64;
        if wall <= 0 || (wall - mono).abs() > DRIFT_MS {
            return false;
        }
        ledger.credit(class, since.wall_ms, now.wall_ms, calendar);
        true
    }

    pub fn set_focus(&mut self, class: Option<String>) {
        self.focus = class;
    }

    pub fn set_presence(&mut self, idle: bool, locked: bool) {
        self.idle = idle;
        self.locked = locked;
    }
}
