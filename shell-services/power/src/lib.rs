//! Battery, charge threshold and power profiles, read from UPower and
//! power-profiles-daemon over the system bus.
//!
//! How low, critical or full a charge is, and how much less often the shell works on
//! battery, are the shell's own settings (`Config.options.battery`, `PowerSaving.qml`),
//! so this crate reports the seat and leaves the scoring to them.
//!
//! Nothing in this crate changes the seat unless it is asked to in so many words:
//! `set_charge_threshold_enabled` and `set_profile` are the only writes.

mod battery;
mod profiles;
mod props;
mod proxy;
mod service;

pub use battery::{
    battery_object_path, parse_cycle_count, Battery, BatteryState, ChargeThreshold, WarningLevel,
};
pub use profiles::{Profile, Profiles};
pub use service::{PowerService, PowerState};
