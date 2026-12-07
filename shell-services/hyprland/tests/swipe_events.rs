//! The swipe plugin posts `koompiswipe` once per pixel a workspace slides. None of it
//! changes what this crate holds, so a whole swipe has to cost the compositor nothing.

use std::path::PathBuf;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::time::Duration;

use koompi_hyprland::{HyprlandService, Ipc};
use koompi_service::PollRate;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::UnixListener;

const SWIPE: [&str; 6] = [
    "koompiswipebegin>>eDP-1",
    "koompiswipe>>eDP-1,2,-12.0",
    "koompiswipe>>eDP-1,2,-40.0",
    "koompiswipe>>eDP-1,2,-120.0",
    "koompiswipe>>eDP-1,2,-400.0",
    "koompiswipeend>>",
];

fn reply_for(command: &str) -> &'static str {
    match command {
        "j/clients" => include_str!("fixtures/clients.json"),
        "j/workspaces" => include_str!("fixtures/workspaces.json"),
        "j/activeworkspace" => include_str!("fixtures/activeworkspace.json"),
        "j/activewindow" => include_str!("fixtures/activewindow.json"),
        "j/monitors" => include_str!("fixtures/monitors.json"),
        "j/layers" => include_str!("fixtures/layers.json"),
        "j/devices" => include_str!("fixtures/devices.json"),
        "binds" => include_str!("fixtures/binds.txt"),
        _ => "",
    }
}

fn scratch_dir() -> PathBuf {
    let dir = std::env::temp_dir().join(format!("koompi-hyprland-swipe-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[tokio::test]
async fn a_swipe_queries_the_compositor_for_nothing() {
    let dir = scratch_dir();
    let commands = UnixListener::bind(dir.join(".socket.sock")).unwrap();
    let events = UnixListener::bind(dir.join(".socket2.sock")).unwrap();
    let queries = Arc::new(AtomicUsize::new(0));

    let counted = queries.clone();
    tokio::spawn(async move {
        loop {
            let Ok((mut stream, _)) = commands.accept().await else { return };
            counted.fetch_add(1, Ordering::SeqCst);
            tokio::spawn(async move {
                let mut command = String::new();
                let _ = stream.read_to_string(&mut command).await;
                let _ = stream.write_all(reply_for(command.trim()).as_bytes()).await;
                let _ = stream.shutdown().await;
            });
        }
    });

    let (connected_tx, connected_rx) = tokio::sync::oneshot::channel();
    let (swiped_tx, swiped_rx) = tokio::sync::oneshot::channel();
    tokio::spawn(async move {
        let Ok((mut stream, _)) = events.accept().await else { return };
        let _ = connected_rx.await;
        // each line further apart than the 30 ms debounce, as a slow swipe arrives
        for line in SWIPE {
            stream.write_all(format!("{line}\n").as_bytes()).await.unwrap();
            tokio::time::sleep(Duration::from_millis(60)).await;
        }
        let _ = swiped_tx.send(());
        std::future::pending::<()>().await;
    });

    let service = HyprlandService::with_ipc(Ipc::new(&dir), PollRate::NORMAL);
    tokio::time::timeout(Duration::from_secs(3), service.ready())
        .await
        .expect("never connected");
    let at_connect = queries.load(Ordering::SeqCst);
    let _ = connected_tx.send(());

    swiped_rx.await.unwrap();
    tokio::time::sleep(Duration::from_millis(200)).await;
    let during = queries.load(Ordering::SeqCst) - at_connect;

    std::fs::remove_dir_all(&dir).ok();
    println!(
        "{} swipe events: {during} queries ({at_connect} at connect)",
        SWIPE.len()
    );
    assert_eq!(during, 0, "{} swipe events cost {during} queries", SWIPE.len());
}
