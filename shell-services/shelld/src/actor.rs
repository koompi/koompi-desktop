//! One task per subscribed service, owning its whole lifecycle: connect, retry, coalesce,
//! and answer commands. The shape is identical for every service, so it lives here once
//! and each service supplies only what differs.

use std::future::Future;
use std::sync::Arc;
use std::time::Duration;

use koompi_service::{Backoff, Error, PollRate};
use serde_json::Value;
use tokio::sync::{mpsc, oneshot, watch};
use tokio::time::Instant;

use crate::out::Out;
use crate::proto::{self, ErrorCode, Failure, Outcome};

pub trait Managed: Sized + Send + Sync + 'static {
    type State: Clone + Send + Sync + 'static;
    type Cmd: Send + 'static;

    const NAME: &'static str;

    fn connect(rate: PollRate) -> impl Future<Output = koompi_service::Result<Self>> + Send;

    fn watch(&self) -> watch::Receiver<Self::State>;

    fn encode(state: &Self::State) -> Value;

    /// Why the backing daemon went away while we were holding it: an outage to announce,
    /// with this as its message, rather than a state to publish. `None` is healthy.
    fn fault(_state: &Self::State) -> Option<String> {
        None
    }

    fn set_poll_rate(&self, _rate: PollRate) {}

    fn apply(self: Arc<Self>, cmd: Self::Cmd) -> impl Future<Output = Outcome> + Send;
}

pub enum Job<C> {
    GetState { id: Option<i64> },
    /// A snapshot for a `subscribe` that named a service already running. It signals
    /// when the state is on the wire, so the subscribe's reply can still land behind it.
    Resend(oneshot::Sender<()>),
    SetPollRate(PollRate),
    Apply { id: Option<i64>, cmd: C },
}

pub type Jobs<M> = mpsc::Sender<Job<<M as Managed>::Cmd>>;

/// Why the loop serving a connected service gave up: the subscription was torn down, or
/// the service was lost, for the reason given, and should be reconnected.
enum Exit {
    Shutdown,
    Lost(String),
}

/// The receiver fires once this service has put its first `state` or `unavailable` on the
/// wire, which is what lets `subscribe` reply after them rather than before.
pub fn spawn<M: Managed>(
    out: Out,
    rate: PollRate,
    debounce: Duration,
) -> (Jobs<M>, oneshot::Receiver<()>) {
    let (tx, rx) = mpsc::channel(32);
    let (ready_tx, ready_rx) = oneshot::channel();
    tokio::spawn(run::<M>(rx, out, rate, debounce, ready_tx));
    (tx, ready_rx)
}

async fn run<M: Managed>(
    mut jobs: mpsc::Receiver<Job<M::Cmd>>,
    out: Out,
    mut rate: PollRate,
    debounce: Duration,
    ready: oneshot::Sender<()>,
) {
    let mut backoff = Backoff::default();
    let mut serial = 0u64;
    let mut announced = false;
    let mut ready = Some(ready);

    loop {
        let service = match M::connect(rate).await {
            Ok(service) => Arc::new(service),
            Err(error) => {
                if !announced {
                    announced = true;
                    out.send(proto::unavailable(M::NAME, reason(&error), error.to_string()));
                    if let Some(ready) = ready.take() {
                        let _ = ready.send(());
                    }
                }
                if !idle::<M>(&mut jobs, &out, &mut rate, backoff.next_delay()).await {
                    return;
                }
                continue;
            }
        };

        backoff.reset();
        serial += 1;
        let sent = M::encode(&service.watch().borrow());
        out.send(proto::state(M::NAME, serial, sent.clone()));
        if let Some(ready) = ready.take() {
            let _ = ready.send(());
        }

        match serve(&service, &mut jobs, &out, &mut serial, debounce, sent).await {
            Exit::Shutdown => return,
            Exit::Lost(why) => {
                announced = true;
                out.send(proto::unavailable(M::NAME, "disconnected", why));
            }
        }
    }
}

/// Down and waiting to retry. Commands are still answered, because a consumer that fires
/// one into a service it cannot see deserves an error rather than silence. False once the
/// subscription is torn down.
async fn idle<M: Managed>(
    jobs: &mut mpsc::Receiver<Job<M::Cmd>>,
    out: &Out,
    rate: &mut PollRate,
    delay: Duration,
) -> bool {
    let deadline = Instant::now() + delay;
    loop {
        tokio::select! {
            _ = tokio::time::sleep_until(deadline) => return true,
            job = jobs.recv() => match job {
                None => return false,
                Some(Job::SetPollRate(new_rate)) => *rate = new_rate,
                // the outage was announced when it started; there is no state to resend
                Some(Job::Resend(done)) => { let _ = done.send(()); }
                Some(Job::GetState { id }) | Some(Job::Apply { id, .. }) => out.send(proto::reply(
                    id,
                    Err(Failure::new(ErrorCode::Unavailable, M::NAME)),
                )),
            },
        }
    }
}

/// `sent` is the state last put on the wire. A change the wire does not carry, such as a
/// keyboard layout switch, leaves the encoding as it was and so sends nothing.
async fn serve<M: Managed>(
    service: &Arc<M>,
    jobs: &mut mpsc::Receiver<Job<M::Cmd>>,
    out: &Out,
    serial: &mut u64,
    debounce: Duration,
    mut sent: Value,
) -> Exit {
    let mut rx = service.watch();
    let mut due: Option<Instant> = None;
    let mut publish = |sent: &mut Value, state: Value| {
        *serial += 1;
        out.send(proto::state(M::NAME, *serial, state.clone()));
        *sent = state;
    };

    loop {
        tokio::select! {
            // while a snapshot is pending the change branch stays off, so everything that
            // lands inside the window collapses into the one borrow_and_update below
            changed = rx.changed(), if due.is_none() => {
                if changed.is_err() {
                    return Exit::Lost(format!("{} stopped answering", M::NAME));
                }
                due = Some(Instant::now() + debounce);
            }
            _ = sleep_until(due), if due.is_some() => {
                due = None;
                let state = rx.borrow_and_update().clone();
                if let Some(why) = M::fault(&state) {
                    return Exit::Lost(why);
                }
                let state = M::encode(&state);
                if state != sent {
                    publish(&mut sent, state);
                }
            }
            job = jobs.recv() => match job {
                None => return Exit::Shutdown,
                Some(Job::SetPollRate(rate)) => service.set_poll_rate(rate),
                Some(Job::GetState { id }) => {
                    publish(&mut sent, M::encode(&rx.borrow()));
                    out.send(proto::reply(id, Ok(())));
                }
                Some(Job::Resend(done)) => {
                    publish(&mut sent, M::encode(&rx.borrow()));
                    let _ = done.send(());
                }
                Some(Job::Apply { id, cmd }) => {
                    // off the loop, so a d-bus round trip does not hold up the snapshots
                    // the same round trip is about to produce
                    let service = Arc::clone(service);
                    let out = out.clone();
                    tokio::spawn(async move {
                        out.send(proto::reply(id, service.apply(cmd).await));
                    });
                }
            },
        }
    }
}

async fn sleep_until(due: Option<Instant>) {
    match due {
        Some(deadline) => tokio::time::sleep_until(deadline).await,
        None => std::future::pending().await,
    }
}

fn reason(error: &Error) -> &'static str {
    match error {
        Error::Unavailable(_) => "no_daemon",
        Error::Bus(_) => "no_bus",
        _ => "refused",
    }
}

#[cfg(test)]
mod tests {
    use std::sync::Mutex;

    use serde_json::json;

    use super::*;

    #[derive(Clone, Default, PartialEq)]
    struct Shown {
        visible: u32,
        hidden: u32,
        fault: Option<String>,
    }

    /// One feed per test, so the tests can run side by side.
    static FEEDS: [Mutex<Option<watch::Receiver<Shown>>>; 2] = [Mutex::new(None), Mutex::new(None)];

    struct Fake<const N: usize>(watch::Receiver<Shown>);

    impl<const N: usize> Managed for Fake<N> {
        type State = Shown;
        type Cmd = ();

        const NAME: &'static str = "fake";

        async fn connect(_rate: PollRate) -> koompi_service::Result<Self> {
            let feed = FEEDS[N].lock().unwrap().clone();
            feed.map(Fake).ok_or_else(|| Error::Unavailable("fake".into()))
        }

        fn watch(&self) -> watch::Receiver<Shown> {
            self.0.clone()
        }

        fn encode(state: &Shown) -> Value {
            json!({"visible": state.visible})
        }

        fn fault(state: &Shown) -> Option<String> {
            state.fault.clone()
        }

        async fn apply(self: Arc<Self>, _cmd: ()) -> Outcome {
            Ok(())
        }
    }

    async fn started<const N: usize>() -> (watch::Sender<Shown>, mpsc::UnboundedReceiver<String>) {
        let (feed, rx) = watch::channel(Shown::default());
        *FEEDS[N].lock().unwrap() = Some(rx);
        let (out, lines) = Out::capture();
        let (jobs, ready) = spawn::<Fake<N>>(out, PollRate::NORMAL, Duration::from_millis(10));
        ready.await.unwrap();
        // the actor stops when its jobs close, and the test outlives this function
        std::mem::forget(jobs);
        (feed, lines)
    }

    async fn next_line(lines: &mut mpsc::UnboundedReceiver<String>) -> Option<Value> {
        let line = tokio::time::timeout(Duration::from_millis(300), lines.recv()).await;
        line.ok().flatten().map(|line| serde_json::from_str(&line).unwrap())
    }

    #[tokio::test]
    async fn a_change_the_wire_does_not_carry_puts_no_line_on_it() {
        let (feed, mut lines) = started::<0>().await;
        assert_eq!(next_line(&mut lines).await.unwrap()["serial"], json!(1));

        feed.send_modify(|state| state.hidden += 1);
        assert_eq!(next_line(&mut lines).await, None, "a hidden change was sent");

        feed.send_modify(|state| state.visible = 7);
        let line = next_line(&mut lines).await.expect("a visible change was not sent");
        assert_eq!(line["state"], json!({"visible": 7}));
        assert_eq!(line["serial"], json!(2));
    }

    #[tokio::test]
    async fn a_service_lost_while_held_says_why_on_the_wire() {
        let (feed, mut lines) = started::<1>().await;
        next_line(&mut lines).await.expect("the first state");

        let why = "protocol: j/clients: expected value at line 1 column 1";
        feed.send_modify(|state| state.fault = Some(why.into()));
        let line = next_line(&mut lines).await.expect("the outage was not announced");
        assert_eq!(line["type"], json!("unavailable"));
        assert_eq!(line["reason"], json!("disconnected"));
        assert_eq!(line["message"], json!(why));
    }
}
