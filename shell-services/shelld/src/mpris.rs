//! `mpris`: the crate's players, as the wire carries them.
//!
//! The crate publishes only when a player says something, and nothing here runs on a
//! clock either. A watch of this daemon's own sits between the crate's and the actor, so
//! an anchor's wall-clock time is taken once and kept with it (see [`crate::mpris_wire`]).
//!
//! `lyrics` follows the same view, so both services share one [`Bus`]: one session bus
//! connection and one set of anchors, made by whichever of the two is subscribed first.

use std::sync::{Arc, Weak};

use koompi_mpris::{MprisService, MprisState};
use koompi_service::Service;
use serde_json::Value;
use tokio::sync::{watch, Mutex};

use crate::actor::Managed;
use crate::mpris_wire::{self, View};
use crate::proto::{ErrorCode, Failure, Outcome, Request};

/// The players and the view of them that `mpris` and `lyrics` both follow. It goes when
/// the last service holding it is unsubscribed.
pub struct Bus {
    // held for its task, which dropping it would stop
    _service: MprisService,
    view: watch::Sender<View>,
}

static SHARED: Mutex<Weak<Bus>> = Mutex::const_new(Weak::new());

/// The live [`Bus`], connecting one when there is none or the last one lost the session
/// bus.
pub async fn shared() -> koompi_service::Result<Arc<Bus>> {
    let mut slot = SHARED.lock().await;
    if let Some(bus) = slot.upgrade().filter(|bus| !bus.view.borrow().lost) {
        return Ok(bus);
    }

    let service = MprisService::connect().await?;
    let mut players = service.subscribe();
    let mut view = View::default();
    view.follow(&players.borrow_and_update());

    let (view, _) = watch::channel(view);
    tokio::spawn(forward(players, view.clone()));
    let bus = Arc::new(Bus {
        _service: service,
        view,
    });
    *slot = Arc::downgrade(&bus);
    Ok(bus)
}

impl Bus {
    pub fn watch(&self) -> watch::Receiver<View> {
        self.view.subscribe()
    }
}

pub struct Mpris {
    bus: Arc<Bus>,
}

/// Read-only: the shell drives its players through `Quickshell.Services.Mpris`.
pub enum MprisCmd {}

impl MprisCmd {
    pub fn parse(request: &Request) -> Result<Self, Failure> {
        Err(Failure::new(ErrorCode::UnknownCommand, request.cmd.clone()))
    }
}

impl Managed for Mpris {
    type State = View;
    type Cmd = MprisCmd;

    const NAME: &'static str = "mpris";

    async fn connect() -> koompi_service::Result<Self> {
        Ok(Self {
            bus: shared().await?,
        })
    }

    fn watch(&self) -> watch::Receiver<View> {
        self.bus.watch()
    }

    fn encode(view: &View) -> Value {
        mpris_wire::encode(view)
    }

    fn fault(view: &View) -> Option<String> {
        view.lost.then(|| "the session bus closed".to_owned())
    }

    async fn apply(self: Arc<Self>, cmd: MprisCmd) -> Outcome {
        match cmd {}
    }
}

/// Ends when the crate's task does, which is how losing the session bus reaches the actor.
async fn forward(mut players: watch::Receiver<MprisState>, view: watch::Sender<View>) {
    while players.changed().await.is_ok() {
        let state = players.borrow_and_update().clone();
        view.send_if_modified(|view| view.follow(&state));
    }
    view.send_modify(|view| view.lost = true);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_command_but_get_state_is_unknown_here() {
        for line in [
            r#"{"cmd":"play_pause","service":"mpris","player":"org.mpris.MediaPlayer2.a"}"#,
            r#"{"cmd":"read_position","service":"mpris","player":"org.mpris.MediaPlayer2.a"}"#,
        ] {
            let request = Request::parse(line).unwrap().unwrap();
            let Err(failure) = MprisCmd::parse(&request);
            assert_eq!(failure.code, ErrorCode::UnknownCommand, "{line}");
        }
    }
}
