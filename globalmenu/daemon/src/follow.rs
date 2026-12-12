// Which Hyprland the menu follows. The user unit can start before the compositor and
// outlives a Hyprland restart within one login, so the compositor is looked for again
// whenever it is gone.

use std::sync::mpsc::Sender;
use std::time::Duration;

use koompi_globalmenu_core::compositor::{Change, Events, Hyprland};

/// How soon the compositor is looked for again after it is gone or not up yet.
const RETRY: Duration = Duration::from_secs(1);

pub enum Follow {
    /// The Hyprland to follow now; None while there is none.
    Compositor(Option<Hyprland>),
    Change(Change),
}

pub fn spawn<E: From<Follow> + Send + 'static>(tx: Sender<E>) {
    std::thread::spawn(move || {
        let mut said = false;
        loop {
            match Hyprland::discover().and_then(|h| h.events().map(|events| (h, events))) {
                Ok((h, events)) => {
                    eprintln!("global-menu: following Hyprland {}", h.signature());
                    said = false;
                    if tx.send(Follow::Compositor(Some(h)).into()).is_err() {
                        return;
                    }
                    if !follow(&tx, events) || tx.send(Follow::Compositor(None).into()).is_err() {
                        return;
                    }
                }
                Err(e) if !said => {
                    eprintln!("global-menu: no compositor to follow yet: {e}");
                    said = true;
                }
                Err(_) => {}
            }
            std::thread::sleep(RETRY);
        }
    });
}

/// False once the daemon is gone; true when the compositor is.
fn follow<E: From<Follow>>(tx: &Sender<E>, mut events: Events) -> bool {
    while let Ok(change) = events.wait_for_change() {
        if tx.send(Follow::Change(change).into()).is_err() {
            return false;
        }
    }
    true
}
