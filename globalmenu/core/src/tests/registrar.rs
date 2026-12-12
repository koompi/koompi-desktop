// registrar.rs's unit tests: the table logic, without a bus.
use super::*;

fn state() -> State {
    State::new(None)
}

#[test]
fn for_pid_picks_the_newest_window_of_that_process() {
    let mut s = state();
    s.insert(1, ":1.5".into(), "/a".into(), 42);
    s.insert(2, ":1.5".into(), "/b".into(), 42);
    s.insert(3, ":1.9".into(), "/c".into(), 43);

    assert_eq!(s.for_pid(42).unwrap().window_id, 2);
    assert_eq!(s.for_pid(43).unwrap().window_id, 3);
    assert!(s.for_pid(99).is_none());
}

#[test]
fn an_announced_menu_is_one_per_process_and_answers_for_it() {
    let mut s = state();
    assert!(s.register_surface(42, ":1.5".into(), "/com/canonical/menu/1".into()));
    assert!(s.register_surface(42, ":1.5".into(), "/com/canonical/menu/2".into()));
    assert_eq!(s.entries().len(), 1);
    assert_eq!(s.for_pid(42).unwrap().window_id, SURFACE | 42);
    assert_eq!(
        s.for_pid(42).unwrap().path,
        "/com/canonical/menu/2",
        "the newest announcement is not the one shown"
    );

    assert!(
        !s.register_surface(0, ":1.5".into(), "/m".into()),
        "pid 0 was taken"
    );
    assert!(
        !s.register_surface(SURFACE | 7, ":1.5".into(), "/m".into()),
        "a flagged pid was taken"
    );
    assert!(
        !s.register_surface(43, ":1.5".into(), "not a path".into()),
        "a bad object path was taken"
    );
    assert_eq!(s.entries().len(), 1);
}

#[test]
fn unregistering_a_pid_drops_its_announced_menu() {
    let mut s = state();
    s.insert(7, ":1.9".into(), "/MenuBar".into(), 99);
    s.register_surface(42, ":1.5".into(), "/com/canonical/menu/1".into());
    assert!(s.unregister(42));
    assert!(s.for_pid(42).is_none());
    assert!(s.unregister(7), "an X11 window id is no longer dropped");
    assert!(!s.unregister(SURFACE | 42));
    assert!(s.entries().is_empty());
}

#[test]
fn an_adopted_menu_is_one_per_process_and_never_a_registration() {
    let mut s = state();
    assert!(s.adopt(42, ":1.5".into(), "/MenuBar/1".into()));
    assert!(
        !s.adopt(42, ":1.5".into(), "/MenuBar/1".into()),
        "re-adopting the same menu changed the table"
    );
    assert!(s.adopt(42, ":1.5".into(), "/MenuBar/2".into()));

    assert_eq!(s.entries().len(), 1);
    assert_eq!(s.adopted(42).unwrap().path, "/MenuBar/2");
    assert_eq!(s.adopted(42).unwrap().window_id, ADOPTED | 42);
    assert!(
        s.for_pid(42).is_none(),
        "an adopted menu answered for a registration"
    );

    s.insert(7, ":1.5".into(), "/MenuBar/3".into(), 42);
    assert_eq!(s.for_pid(42).unwrap().window_id, 7);
    assert!(s.drop_service(":1.5"));
    assert!(
        s.adopted(42).is_none(),
        "the application left and its adopted menu stayed"
    );
}

#[test]
fn registering_the_same_window_replaces_rather_than_duplicates() {
    let mut s = state();
    s.insert(7, ":1.5".into(), "/old".into(), 42);
    s.insert(7, ":1.6".into(), "/new".into(), 43);

    assert_eq!(s.entries().len(), 1);
    assert_eq!(s.for_window(7).unwrap().path, "/new");
}

#[test]
fn drop_service_forgets_every_window_of_that_connection() {
    let mut s = state();
    s.insert(1, ":1.5".into(), "/a".into(), 42);
    s.insert(2, ":1.5".into(), "/b".into(), 42);
    s.insert(3, ":1.9".into(), "/c".into(), 43);

    assert!(s.drop_service(":1.5"));
    assert_eq!(s.entries().len(), 1);
    assert!(!s.drop_service(":1.5"));
}

#[test]
fn mirror_round_trips() {
    let mut s = state();
    s.insert(4243, ":1.5".into(), "/MenuBar".into(), 42);
    s.insert(4244, ":1.6".into(), "/MenuBar".into(), 43);

    let text = s.to_text();
    let mut restored = state();
    let n = restored.restore_from_text(&text, |_| true, |_| 0);

    assert_eq!(n, 2);
    assert_eq!(restored.entries().len(), 2);
    assert_eq!(restored.for_window(4243).unwrap().service, ":1.5");
}

// The bus check inside restore is what stops a dead application coming back
// from the mirror; the e2e suite asserts this at the process level.
#[test]
fn restore_drops_entries_whose_application_has_exited() {
    let mut s = state();
    let text = "1\t:1.5\t/MenuBar\n2\t:1.6\t/MenuBar\n";

    let n = s.restore_from_text(text, |svc| svc == ":1.6", |_| 0);

    assert_eq!(n, 1);
    assert_eq!(s.entries().len(), 1);
    assert_eq!(s.entries()[0].service, ":1.6");
}

#[test]
fn restore_does_not_duplicate_what_is_already_held() {
    let mut s = state();
    s.insert(4245, ":1.5".into(), "/MenuBar".into(), 42);
    let text = s.to_text();

    let n = s.restore_from_text(&text, |_| true, |_| 42);

    assert_eq!(n, 1);
    assert_eq!(s.entries().len(), 1);
}

#[test]
fn a_malformed_mirror_line_is_skipped_not_fatal() {
    let mut s = state();
    let text = "notanumber\t:1.5\t/M\n\n5\t:1.6\n6\t:1.7\t/OK\n";

    let n = s.restore_from_text(text, |_| true, |_| 0);

    assert_eq!(n, 1);
    assert_eq!(s.entries()[0].window_id, 6);
}

#[test]
fn a_displaced_daemon_does_not_write_the_mirror() {
    let dir = std::env::temp_dir().join(format!("gm-test-{}", std::process::id()));
    let _ = std::fs::create_dir_all(&dir);
    let mut s = State::new(Some(dir.clone()));
    s.insert(1, ":1.5".into(), "/a".into(), 42);

    s.set_owns_name(false);
    s.persist();
    assert!(
        s.read_mirror().is_none(),
        "a daemon without the name wrote the mirror"
    );

    s.set_owns_name(true);
    s.persist();
    assert!(s.read_mirror().is_some());

    let _ = std::fs::remove_dir_all(&dir);
}
