//! How long each app had focus, by local day.
//!
//! The service is fed the focused window's class and told when the session is idle or
//! locked; it takes no compositor crate, so `koompi-shelld` maps the `hyprland` service's
//! state into it. Only window classes and seconds are kept, in `usage.json` under
//! `$XDG_STATE_HOME/koompi`, for [`ledger::DAYS_KEPT`] days. Never a window title.

pub mod day;
pub mod ledger;
pub mod meter;
pub mod service;
pub mod store;

pub use day::{Calendar, Day, Fixed, Local};
pub use ledger::{Ledger, Spent, UsageState};
pub use meter::{Meter, Stamp};
pub use service::{UsageConfig, UsageService};
