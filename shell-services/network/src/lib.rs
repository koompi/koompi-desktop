//! D09 network: the one service with no Quickshell builtin behind it.
//!
//! One signal subscription on the system bus and a read of only what the signal
//! invalidated: see [`refresh`]. No subprocess is spawned.
//!
//! - An SSID is `ay` on the wire, and [`Ssid`] keeps it that way. Going through nmcli's
//!   terse output loses the bytes before the shell ever sees them.
//! - `Connectivity` distinguishes a captive portal from a working link.
//! - A network that blocks plain HTTP fails NetworkManager's check and reads `Limited`
//!   while HTTPS works; [`probe`] tries the check host on 443 before believing it.
//! - The security label comes from the `Flags` / `WpaFlags` / `RsnFlags` triple, so a
//!   consumer can ask whether a network wants a passphrase or an EAP identity, not just
//!   read the string nmcli would have printed.
//!
//! ```no_run
//! use koompi_network::NetworkService;
//! use koompi_service::Service;
//!
//! # async fn run() -> koompi_service::Result<()> {
//! let network = NetworkService::connect().await?;
//! let state = network.state();
//! println!("{} on {}", state.network_name(), state.connectivity.as_str());
//! # Ok(())
//! # }
//! ```

pub mod ap;
pub mod enums;
pub mod model;
pub mod probe;
mod props;
pub mod proxy;
pub mod refresh;
pub mod settings;
pub mod service;

pub use ap::{strongest_per_ssid, AccessPoint, Security, Ssid};
pub use enums::{ActiveState, Connectivity, DeviceState, DeviceType, NmState, WifiStatus};
pub use model::{ActiveConnection, Device, NetworkState, WifiState, WiredDevice};
pub use refresh::{refresh_for_properties, refresh_for_signal, Refresh};
pub use service::NetworkService;
