//! The one Hyprland connection shelld holds. `hyprland` publishes it and `usage` follows
//! its focused window, so both share it: one socket2 subscription, made by whichever of
//! the two is subscribed first, gone when the last of them is unsubscribed.

use std::sync::{Arc, Weak};
use std::time::Duration;

use koompi_hyprland::HyprlandService;
use tokio::sync::Mutex;

/// The compositor is reachable the moment its socket is, but the state behind it is empty
/// until the first query lands. `SessionRestore.qml` replays a saved session when it
/// sees no windows, so publishing that empty snapshot would relaunch a desktop that is
/// already open.
const FIRST_QUERY: Duration = Duration::from_secs(2);

static SHARED: Mutex<Weak<HyprlandService>> = Mutex::const_new(Weak::new());

/// The live connection once its first query has landed, starting one when there is none.
/// A held connection that has lost the compositor is waited on rather than replaced: its
/// own worker is already reconnecting.
pub async fn shared() -> koompi_service::Result<Arc<HyprlandService>> {
    let mut slot = SHARED.lock().await;
    let service = match slot.upgrade() {
        Some(service) => service,
        None => {
            let service = Arc::new(HyprlandService::start().await?);
            *slot = Arc::downgrade(&service);
            service
        }
    };
    drop(slot);
    tokio::time::timeout(FIRST_QUERY, service.ready())
        .await
        .map_err(|_| koompi_service::Error::Unavailable("hyprland did not answer its socket".into()))?;
    Ok(service)
}
