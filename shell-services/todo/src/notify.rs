//! Reminders: a notice when a timed task's moment comes, and once a day from 08:00 a brief of what the day holds.
//! Nothing is said while logind says the session is locked; it waits for the unlock. A notice is marked said only once
//! the notification server took it, so one missed while the shell restarts comes at the next pass.

use koompi_todo::order::{self, Section};
use koompi_todo::task::Due;
use koompi_todo::{store, time};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::Duration;
use zvariant::Value;

const BRIEF_HOUR: u32 = 8;
const PASS: Duration = Duration::from_secs(20);
const APP: &str = "To-do";

fn brief_file() -> PathBuf {
    store::state_dir().join("koompi/todo-brief")
}

/// a click on the notice opens the island on the to-do list
fn open_argv() -> String {
    serde_json::json!(["qs", "-c", "koompi", "ipc", "call", "island", "pageWith", "day", "todo"]).to_string()
}

async fn send(conn: &zbus::Connection, title: &str, body: &str, critical: bool, timeout_ms: i32) -> zbus::Result<()> {
    let mut hints: HashMap<&str, Value> = HashMap::new();
    hints.insert("urgency", Value::U8(if critical { 2 } else { 1 }));
    hints.insert("koompi-exec-argv", Value::from(open_argv()));
    hints.insert("desktop-entry", Value::from("koompi-todo"));
    let actions: Vec<&str> = Vec::new();
    conn.call_method(
        Some("org.freedesktop.Notifications"),
        "/org/freedesktop/Notifications",
        Some("org.freedesktop.Notifications"),
        "Notify",
        &(APP, 0u32, "task-due", title, body, actions, hints, timeout_ms),
    )
    .await
    .map(|_| ())
}

/// whether the graphical session is locked; no logind reads as unlocked
async fn locked(system: Option<&zbus::Connection>) -> bool {
    let Some(system) = system else { return false };
    let read = async {
        let user = zbus::Proxy::new(system, "org.freedesktop.login1", "/org/freedesktop/login1/user/self", "org.freedesktop.login1.User").await?;
        let (_, session): (String, zvariant::OwnedObjectPath) = user.get_property("Display").await?;
        let session = zbus::Proxy::new(system, "org.freedesktop.login1", session, "org.freedesktop.login1.Session").await?;
        session.get_property::<bool>("LockedHint").await
    };
    read.await.unwrap_or(false)
}

/// the body is markup to the notification server: a task's own words are shown as written
fn escape(text: &str) -> String {
    text.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;")
}

fn clock(due: Due) -> String {
    match due {
        Due::At(m) => format!("{:02}:{:02}", m.min / 60, m.min % 60),
        _ => String::new(),
    }
}

async fn pass(path: &Path, session: &zbus::Connection, system: Option<&zbus::Connection>) -> Result<(), String> {
    if locked(system).await {
        return Ok(());
    }
    let now = time::now();
    // a task another program added with no id gets one first, so it can be marked said
    let list = store::update_then(path, |_| (), |l, ()| l.to_vec()).map_err(|e| e.to_string())?;

    let due = order::to_alert(&list, now);
    if !due.is_empty() {
        let high = due.iter().any(|&i| list[i].priority() == 1);
        let (title, body) = if let [i] = due[..] {
            (list[i].content.clone(), format!("Due at {}", clock(list[i].due())))
        } else {
            (format!("{} tasks are due", due.len()), due.iter().map(|&i| escape(&list[i].content)).collect::<Vec<_>>().join("\n"))
        };
        // it stays until it is seen
        send(session, &title, &body, high, 0).await.map_err(|e| format!("notify: {e}"))?;
        let said: Vec<(Option<String>, Option<String>)> = due.iter().map(|&i| (list[i].id.clone(), list[i].due.clone())).collect();
        store::update(path, |l| {
            for t in l.iter_mut() {
                if said.iter().any(|(id, due)| id.is_some() && *id == t.id && *due == t.due) {
                    t.alerted = t.due.clone();
                }
            }
        })
        .map_err(|e| e.to_string())?;
    }

    let today = now.day.to_string();
    let said = std::fs::read_to_string(brief_file()).unwrap_or_default();
    if now.hour() >= BRIEF_HOUR && said.trim() != today {
        let day: Vec<_> = order::arrange(&list, now)
            .into_iter()
            .filter(|&(i, s)| !list[i].done && matches!(s, Section::Overdue | Section::Today))
            .collect();
        if !day.is_empty() {
            let late = day.iter().filter(|(_, s)| *s == Section::Overdue).count();
            let mut title = if day.len() == 1 { "1 task for today".to_string() } else { format!("{} tasks for today", day.len()) };
            if late > 0 {
                title.push_str(&format!(" · {late} overdue"));
            }
            let lines: Vec<String> = day.iter().take(4).map(|&(i, _)| format!("{} {}", clock(list[i].due()), escape(&list[i].content)).trim().to_string()).collect();
            send(session, &title, &lines.join("\n"), false, 15_000).await.map_err(|e| format!("notify: {e}"))?;
        }
        if let Some(dir) = brief_file().parent() {
            let _ = std::fs::create_dir_all(dir);
        }
        std::fs::write(brief_file(), &today).map_err(|e| e.to_string())?;
    }
    Ok(())
}

fn runtime() -> tokio::runtime::Runtime {
    tokio::runtime::Builder::new_current_thread().enable_all().build().expect("a tokio runtime")
}

pub fn run_once(path: &Path) -> Result<(), String> {
    runtime().block_on(async {
        let session = zbus::Connection::session().await.map_err(|e| format!("session bus: {e}"))?;
        let system = zbus::Connection::system().await.ok();
        pass(path, &session, system.as_ref()).await
    })
}

pub fn daemon(path: &Path) -> ! {
    runtime().block_on(async {
        let mut session: Option<zbus::Connection> = None;
        let system = zbus::Connection::system().await.ok();
        // the same trouble every 20 s is said once, and again only when it changes
        let mut last = String::new();
        loop {
            if session.is_none() {
                session = zbus::Connection::session().await.ok();
            }
            if let Some(conn) = &session {
                match pass(path, conn, system.as_ref()).await {
                    Ok(()) => last.clear(),
                    Err(e) => {
                        if e != last {
                            eprintln!("koompi-todo: {e}");
                        }
                        if e.starts_with("notify") {
                            // the server may have gone with the shell; ask the bus again next time
                            session = None;
                        }
                        last = e;
                    }
                }
            }
            tokio::time::sleep(PASS).await;
        }
    })
}
