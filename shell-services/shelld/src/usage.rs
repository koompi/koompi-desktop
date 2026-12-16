//! `usage`: koompi-usage, fed the focused window's class from the connection `hyprland`
//! shares (see [`crate::hypr`]), and told by the shell when the session is idle or locked.
//!
//! It never goes unavailable: with no compositor nothing is focused, and the days already
//! counted are still a state.

use std::sync::Arc;

use koompi_hyprland::HyprlandState;
use koompi_service::{Backoff, Service};
use koompi_usage::{Spent, UsageConfig, UsageService, UsageState};
use serde_json::{json, Value};
use tokio::sync::watch;
use tokio::task::JoinHandle;

use crate::actor::Managed;
use crate::hypr;
use crate::proto::{ErrorCode, Failure, Outcome, Request};

pub enum UsageCmd {
    Presence { idle: bool, locked: bool },
}

impl UsageCmd {
    pub fn parse(request: &Request) -> Result<Self, Failure> {
        match request.cmd.as_str() {
            "presence" => Ok(Self::Presence {
                idle: request.bool("idle")?,
                locked: request.bool("locked")?,
            }),
            other => Err(Failure::new(ErrorCode::UnknownCommand, other)),
        }
    }
}

pub struct Usage {
    service: UsageService,
    follow: JoinHandle<()>,
}

impl Drop for Usage {
    fn drop(&mut self) {
        self.follow.abort();
    }
}

impl Managed for Usage {
    type State = UsageState;
    type Cmd = UsageCmd;

    const NAME: &'static str = "usage";

    async fn connect() -> koompi_service::Result<Self> {
        let (focus, rx) = watch::channel(None);
        let follow = tokio::spawn(follow(focus));
        let service = UsageService::start(rx, UsageConfig::from_env());
        Ok(Self { service, follow })
    }

    fn watch(&self) -> watch::Receiver<UsageState> {
        self.service.subscribe()
    }

    fn encode(state: &UsageState) -> Value {
        encode(state)
    }

    async fn apply(self: Arc<Self>, cmd: UsageCmd) -> Outcome {
        match cmd {
            UsageCmd::Presence { idle, locked } => self.service.presence(idle, locked),
        }
        Ok(())
    }
}

/// Holds the shared connection for as long as `usage` is subscribed, and keeps asking for
/// one while there is no compositor.
async fn follow(focus: watch::Sender<Option<String>>) {
    let mut backoff = Backoff::default();
    loop {
        let Ok(hyprland) = hypr::shared().await else {
            focus.send_replace(None);
            backoff.wait().await;
            continue;
        };
        backoff.reset();
        let mut state = hyprland.subscribe();
        loop {
            let class = focused(&state.borrow_and_update());
            focus.send_if_modified(|current| {
                let changed = *current != class;
                *current = class;
                changed
            });
            if state.changed().await.is_err() {
                break;
            }
        }
    }
}

/// The focused window's class, `None` with nothing focused or no compositor answering.
pub fn focused(state: &HyprlandState) -> Option<String> {
    if !state.connected {
        return None;
    }
    let window = state.active_window.as_ref()?;
    (!window.class.is_empty()).then(|| window.class.clone())
}

fn spent(list: &[Spent]) -> Vec<Value> {
    list.iter()
        .map(|s| json!({"class": s.class, "seconds": s.seconds}))
        .collect()
}

pub fn encode(state: &UsageState) -> Value {
    json!({
        "day": state.day.to_string(),
        "today": spent(&state.today),
        "days": state
            .days
            .iter()
            .map(|(day, seconds)| json!({"day": day.to_string(), "seconds": seconds}))
            .collect::<Vec<_>>(),
        "week": spent(&state.week),
        "ranking": state.ranking,
    })
}

#[cfg(test)]
mod tests {
    use koompi_hyprland::Client;
    use koompi_usage::Day;

    use super::*;

    fn request(line: &str) -> Result<UsageCmd, Failure> {
        UsageCmd::parse(&Request::parse(line).unwrap().unwrap())
    }

    #[test]
    fn presence_wants_both_booleans() {
        assert!(matches!(
            request(r#"{"cmd":"presence","idle":true,"locked":false}"#),
            Ok(UsageCmd::Presence { idle: true, locked: false })
        ));
        for bad in [r#"{"cmd":"presence","idle":true}"#, r#"{"cmd":"presence","idle":1,"locked":false}"#] {
            let Err(failure) = request(bad) else {
                panic!("{bad} was taken");
            };
            assert_eq!(failure.code, ErrorCode::BadRequest);
        }
        let Err(other) = request(r#"{"cmd":"forget"}"#) else {
            panic!("forget is not a command here");
        };
        assert_eq!(other.code, ErrorCode::UnknownCommand);
    }

    #[test]
    fn the_focused_class_needs_a_compositor_and_a_window_with_a_class() {
        let mut state = HyprlandState {
            connected: true,
            ..HyprlandState::default()
        };
        assert_eq!(focused(&state), None, "nothing focused");
        state.active_window = Some(Client {
            class: "kitty".into(),
            title: "secret plans".into(),
            ..Client::default()
        });
        assert_eq!(focused(&state).as_deref(), Some("kitty"));
        state.connected = false;
        assert_eq!(focused(&state), None, "a compositor that went away focuses nothing");
        state.connected = true;
        state.active_window.as_mut().unwrap().class.clear();
        assert_eq!(focused(&state), None);
    }

    #[test]
    fn the_state_carries_the_fields_the_document_names_and_no_title() {
        let today = Day::parse("2026-12-17").unwrap();
        let state = UsageState {
            day: today,
            today: vec![Spent { class: "kitty".into(), seconds: 90 }],
            days: vec![(today.back(1), 30), (today, 90)],
            week: vec![Spent { class: "kitty".into(), seconds: 120 }],
            ranking: vec!["kitty".into()],
        };
        assert_eq!(
            encode(&state),
            json!({
                "day": "2026-12-17",
                "today": [{"class": "kitty", "seconds": 90}],
                "days": [{"day": "2026-12-16", "seconds": 30}, {"day": "2026-12-17", "seconds": 90}],
                "week": [{"class": "kitty", "seconds": 120}],
                "ranking": ["kitty"],
            })
        );
    }
}
