//! The file: classes and seconds only, written whole, and a bad one moved aside.

use std::path::PathBuf;
use std::sync::atomic::{AtomicU32, Ordering};

use koompi_usage::store::{self, Loaded};
use koompi_usage::{Day, Ledger};

fn scratch() -> PathBuf {
    static N: AtomicU32 = AtomicU32::new(0);
    let dir = std::env::temp_dir().join(format!(
        "koompi-usage-test-{}-{}",
        std::process::id(),
        N.fetch_add(1, Ordering::Relaxed)
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn a_saved_ledger_reads_back_in_whole_seconds() {
    let dir = scratch();
    let path = dir.join("koompi/usage.json");
    let mut ledger = Ledger::default();
    let today = Day::parse("2026-12-17").unwrap();
    ledger.add(today, "kitty", 61_900);
    ledger.add(today, "blip", 300);
    store::save(&path, &ledger).unwrap();

    let text = std::fs::read_to_string(&path).unwrap();
    assert_eq!(text, r#"{"version":1,"days":{"2026-12-17":{"kitty":61}}}"#);
    let Loaded::Read(back) = store::load(&path) else {
        panic!("the file it wrote did not read back");
    };
    assert_eq!(back.days[&today]["kitty"], 61_000);
    assert_eq!(std::fs::read_dir(path.parent().unwrap()).unwrap().count(), 1, "a temp file was left");
    std::fs::remove_dir_all(dir).unwrap();
}

#[test]
fn no_file_is_an_empty_ledger() {
    let dir = scratch();
    assert_eq!(store::load(&dir.join("usage.json")), Loaded::Missing);
    std::fs::remove_dir_all(dir).unwrap();
}

#[test]
fn a_corrupt_file_is_moved_aside_and_counting_starts_afresh() {
    let dir = scratch();
    let path = dir.join("usage.json");
    for bad in [
        "{\"version\":1,\"days\":{\"2026-12-17\":{\"kitty\":",
        "[1, 2, 3]",
        r#"{"version":9,"days":{}}"#,
        r#"{"version":1,"days":{"yesterday":{"kitty":5}}}"#,
        r#"{"version":1,"days":{"2026-12-17":{"kitty":-5}}}"#,
    ] {
        std::fs::write(&path, bad).unwrap();
        let Loaded::Corrupt(Some(aside), _) = store::load(&path) else {
            panic!("{bad} was believed");
        };
        assert_eq!(std::fs::read_to_string(&aside).unwrap(), bad);
        assert!(!path.exists(), "the corrupt file was left where the next save goes");
        assert_eq!(store::load(&path).ledger(), Ledger::default());
    }
    std::fs::remove_dir_all(dir).unwrap();
}
