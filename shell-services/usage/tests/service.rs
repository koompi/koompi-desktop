//! The service on real clocks, briefly: it counts the focus it is fed, stops for the shell's
//! idle and lock, and writes what it counted when it goes.

use std::sync::Arc;
use std::time::Duration;

use koompi_service::Service;
use koompi_usage::store::{self, Loaded};
use koompi_usage::{Fixed, UsageConfig, UsageService};
use tokio::sync::watch;

fn config(path: std::path::PathBuf) -> UsageConfig {
    UsageConfig {
        path: Some(path),
        tick: Duration::from_millis(100),
        publish: Duration::from_millis(300),
        calendar: Arc::new(Fixed(0)),
    }
}

#[tokio::test]
async fn it_counts_the_focus_it_is_fed_and_writes_it_when_dropped() {
    let dir = std::env::temp_dir().join(format!("koompi-usage-service-{}", std::process::id()));
    let path = dir.join("usage.json");
    let _ = std::fs::remove_dir_all(&dir);

    let (focus, rx) = watch::channel(Some("kitty".to_owned()));
    let service = UsageService::start(rx, config(path.clone()));
    assert_eq!(service.counting().as_deref(), Some("kitty"));
    let mut states = service.subscribe();

    tokio::time::sleep(Duration::from_millis(1300)).await;
    service.presence(true, false);
    assert_eq!(service.counting(), None, "idle is not counted");
    let today = states.borrow_and_update().today.clone();
    assert_eq!(today.len(), 1);
    assert_eq!(today[0].class, "kitty");
    assert!(today[0].seconds >= 1, "{today:?}");
    let counted = today[0].seconds;

    // idle: a second of focus on another class counts for no one
    focus.send(Some("firefox".into())).unwrap();
    tokio::time::sleep(Duration::from_millis(1100)).await;
    service.presence(false, true);
    assert_eq!(service.counting(), None, "locked is not counted");
    assert!(states.borrow().today.iter().all(|s| s.class == "kitty"));

    service.presence(false, false);
    assert_eq!(service.counting().as_deref(), Some("firefox"));
    tokio::time::sleep(Duration::from_millis(1100)).await;
    drop(service);

    let Loaded::Read(ledger) = store::load(&path) else {
        panic!("nothing was written on drop");
    };
    let classes = ledger.days.values().next().unwrap();
    assert_eq!(classes["kitty"] / 1000, counted);
    assert!(classes["firefox"] >= 1000, "{classes:?}");
    std::fs::remove_dir_all(dir).unwrap();
}
