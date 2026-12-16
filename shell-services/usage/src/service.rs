//! One task follows the focused window's class and ticks; the shell says when the session
//! is idle or locked. Everything it counts is in memory, written to disk at most once a
//! [`UsageConfig::publish`] and when the service is dropped.

use std::path::PathBuf;
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use koompi_service::Service;
use tokio::sync::watch;
use tokio::task::JoinHandle;
use tokio::time::MissedTickBehavior;

use crate::day::{Calendar, Day, Local};
use crate::ledger::{Ledger, UsageState};
use crate::meter::{Meter, Stamp};
use crate::store::{self, Loaded};

pub struct UsageConfig {
    /// `None` keeps nothing on disk.
    pub path: Option<PathBuf>,
    /// How often the open stretch is closed and credited, so a suspend costs at most this.
    pub tick: Duration,
    /// How often the state is published and the file written.
    pub publish: Duration,
    pub calendar: Arc<dyn Calendar>,
}

impl UsageConfig {
    pub fn from_env() -> Self {
        Self {
            path: Some(store::default_path()),
            tick: Duration::from_secs(10),
            publish: Duration::from_secs(60),
            calendar: Arc::new(Local),
        }
    }
}

struct Core {
    ledger: Ledger,
    meter: Meter,
    path: Option<PathBuf>,
    dirty: bool,
    calendar: Arc<dyn Calendar>,
    origin: Instant,
}

impl Core {
    fn now(&self) -> Stamp {
        let wall = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default();
        Stamp {
            mono_ms: self.origin.elapsed().as_millis() as u64,
            wall_ms: wall.as_millis() as i64,
        }
    }

    fn today(&self) -> Day {
        self.calendar.day(self.now().wall_ms.div_euclid(1000))
    }

    fn settle(&mut self) {
        let now = self.now();
        if self.meter.settle(now, &mut self.ledger, &*self.calendar) {
            self.dirty = true;
        }
    }

    fn publish(&mut self, state: &watch::Sender<UsageState>) {
        let today = self.today();
        if self.ledger.prune(today) {
            self.dirty = true;
        }
        let next = self.ledger.snapshot(today);
        state.send_if_modified(|shown| {
            let changed = *shown != next;
            *shown = next;
            changed
        });
    }

    fn save(&mut self) {
        let Some(path) = self.path.as_ref().filter(|_| self.dirty) else {
            return;
        };
        match store::save(path, &self.ledger) {
            Ok(()) => self.dirty = false,
            Err(error) => eprintln!("koompi-usage: could not write {}: {error}", path.display()),
        }
    }
}

pub struct UsageService {
    state: watch::Sender<UsageState>,
    core: Arc<Mutex<Core>>,
    task: JoinHandle<()>,
}

impl Service for UsageService {
    type State = UsageState;

    fn state(&self) -> UsageState {
        self.state.borrow().clone()
    }

    fn subscribe(&self) -> watch::Receiver<UsageState> {
        self.state.subscribe()
    }
}

impl UsageService {
    /// `focus` is the focused window's class, `None` with nothing focused. Loading never
    /// fails: a missing or unreadable file starts an empty ledger.
    pub fn start(mut focus: watch::Receiver<Option<String>>, config: UsageConfig) -> Self {
        let ledger = match config.path.as_deref().map(store::load) {
            Some(Loaded::Corrupt(aside, why)) => {
                let aside = aside.map_or("left in place".into(), |p| p.display().to_string());
                eprintln!("koompi-usage: started afresh, the old file was unreadable ({why}); {aside}");
                Ledger::default()
            }
            Some(loaded) => loaded.ledger(),
            None => Ledger::default(),
        };
        let mut core = Core {
            ledger,
            meter: Meter::default(),
            path: config.path,
            dirty: false,
            calendar: config.calendar,
            origin: Instant::now(),
        };
        core.settle();
        core.meter.set_focus(focus.borrow_and_update().clone());

        let state = watch::Sender::new(UsageState::default());
        core.publish(&state);
        let core = Arc::new(Mutex::new(core));
        let task = tokio::spawn(run(
            Arc::clone(&core),
            state.clone(),
            focus,
            config.tick,
            config.publish,
        ));
        Self { state, core, task }
    }

    /// The session went idle or was locked, or came back. Publishes at once, so the time
    /// up to now is on the wire.
    pub fn presence(&self, idle: bool, locked: bool) {
        let mut core = lock(&self.core);
        core.settle();
        core.meter.set_presence(idle, locked);
        core.publish(&self.state);
    }

    /// The class being counted now, if any.
    pub fn counting(&self) -> Option<String> {
        lock(&self.core).meter.counting().map(str::to_owned)
    }
}

impl Drop for UsageService {
    fn drop(&mut self) {
        self.task.abort();
        let mut core = lock(&self.core);
        core.settle();
        core.save();
    }
}

fn lock(core: &Mutex<Core>) -> MutexGuard<'_, Core> {
    core.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

async fn run(
    core: Arc<Mutex<Core>>,
    state: watch::Sender<UsageState>,
    mut focus: watch::Receiver<Option<String>>,
    tick: Duration,
    publish: Duration,
) {
    let mut ticks = tokio::time::interval(tick);
    ticks.set_missed_tick_behavior(MissedTickBehavior::Delay);
    ticks.tick().await;
    let mut following = true;
    let mut published = Instant::now();

    loop {
        tokio::select! {
            changed = focus.changed(), if following => {
                // the focus feed ending is nothing focused, not the end of counting the day
                following = changed.is_ok();
                let class = if following { focus.borrow_and_update().clone() } else { None };
                let mut core = lock(&core);
                core.settle();
                core.meter.set_focus(class);
            }
            _ = ticks.tick() => {
                let mut core = lock(&core);
                core.settle();
                // midnight republishes within a tick, whatever the publish interval
                if published.elapsed() >= publish || core.today() != state.borrow().day {
                    published = Instant::now();
                    core.publish(&state);
                    core.save();
                }
            }
        }
    }
}
