//! The cache key, the sidecar beside a file, and where a position anchor puts the player.

use std::ffi::OsStr;
use std::os::unix::ffi::OsStrExt;
use std::path::PathBuf;

use koompi_lyrics::track::{key, normalise, sidecar_path};
use koompi_lyrics::{Anchor, Track};

fn track(artist: &str, title: &str, length_us: i64) -> Track {
    Track {
        bus_name: "org.mpris.MediaPlayer2.test".into(),
        title: Some(title.into()),
        artists: vec![artist.into(), "Featured".into()],
        album: None,
        length_us: Some(length_us),
        url: None,
    }
}

#[test]
fn case_and_spacing_never_make_two_keys_for_one_song() {
    assert_eq!(normalise("  The   Beatles\t"), "the beatles");
    assert_eq!(
        key("The Beatles", "Let It Be", Some(243)),
        key("  the beatles ", "LET  IT BE", Some(243))
    );
    assert_eq!(key("ស៊ីន ស៊ីសាមុត", "ចម្រៀង", Some(200)).len(), 16);
}

#[test]
fn the_length_counts_to_the_nearest_second() {
    let a = track("Artist", "Song", 232_600_000);
    let b = track("Artist", "Song", 233_400_000);
    let c = track("Artist", "Song", 234_600_000);
    assert_eq!(a.seconds(), Some(233));
    assert_eq!(a.key(), b.key(), "232.6 s and 233.4 s are both 233");
    assert_ne!(a.key(), c.key(), "234.6 s is another length");
}

#[test]
fn a_different_artist_title_or_length_is_a_different_key() {
    let base = key("Artist", "Song", Some(200));
    assert_ne!(base, key("Other", "Song", Some(200)));
    assert_ne!(base, key("Artist", "Other", Some(200)));
    assert_ne!(base, key("Artist", "Song", None));
    assert_ne!(key("ab", "c", None), key("a", "bc", None), "the fields do not run together");
}

#[test]
fn the_key_uses_the_first_artist_only() {
    let mut solo = track("Artist", "Song", 200_000_000);
    solo.artists.truncate(1);
    assert_eq!(solo.key(), track("Artist", "Song", 200_000_000).key());
}

#[test]
fn a_percent_encoded_file_url_is_the_path_beside_it_with_lrc() {
    assert_eq!(
        sidecar_path("file:///home/me/Music/My%20Song%20%231.flac"),
        Some(PathBuf::from("/home/me/Music/My Song #1.lrc"))
    );
    assert_eq!(
        sidecar_path("file://localhost/music/a.mp3"),
        Some(PathBuf::from("/music/a.lrc"))
    );
    assert_eq!(
        sidecar_path("FILE:///music/no-extension"),
        Some(PathBuf::from("/music/no-extension.lrc"))
    );
}

#[test]
fn khmer_in_a_file_url_decodes_to_its_utf8_name() {
    let url = "file:///music/%E1%9E%85%E1%9E%98%E1%9F%92%E1%9E%9A%E1%9F%80%E1%9E%84.ogg";
    assert_eq!(sidecar_path(url), Some(PathBuf::from("/music/ចម្រៀង.lrc")));
}

#[test]
fn a_name_that_is_not_utf8_still_finds_its_file() {
    let path = sidecar_path("file:///music/caf%E9.mp3").expect("a path");
    assert_eq!(path.as_os_str(), OsStr::from_bytes(b"/music/caf\xe9.lrc"));
}

#[test]
fn a_stray_percent_is_kept_rather_than_guessed_at() {
    assert_eq!(
        sidecar_path("file:///music/100%25%20pure%2.mp3"),
        Some(PathBuf::from("/music/100% pure%2.lrc"))
    );
    assert_eq!(
        sidecar_path("file:///music/a%+fb.mp3"),
        Some(PathBuf::from("/music/a%+fb.lrc"))
    );
}

#[test]
fn only_a_local_file_has_a_sidecar() {
    for url in [
        "https://example.com/song.mp3",
        "file://otherhost/music/a.mp3",
        "file:relative.mp3",
        "file:///",
        "spotify:track:123",
        "",
    ] {
        assert_eq!(sidecar_path(url), None, "{url}");
    }
}

#[test]
fn a_query_or_fragment_is_not_part_of_the_path() {
    assert_eq!(
        sidecar_path("file:///music/a.mp3?t=10#x"),
        Some(PathBuf::from("/music/a.lrc"))
    );
}

#[test]
fn an_advancing_anchor_moves_with_the_clock_and_a_paused_one_does_not() {
    let playing = Anchor {
        position_us: 10_000_000,
        at_ms: 1_000_000,
        rate: 1.0,
        advancing: true,
    };
    assert_eq!(playing.position_ms_at(1_000_000, None), 10_000);
    assert_eq!(playing.position_ms_at(1_002_500, None), 12_500);

    let fast = Anchor { rate: 2.0, ..playing };
    assert_eq!(fast.position_ms_at(1_001_000, None), 12_000);

    let paused = Anchor {
        advancing: false,
        ..playing
    };
    assert_eq!(paused.position_ms_at(1_060_000, None), 10_000);
}

#[test]
fn the_position_is_clamped_to_the_track() {
    let anchor = Anchor {
        position_us: 170_000_000,
        at_ms: 0,
        rate: 1.0,
        advancing: true,
    };
    assert_eq!(anchor.position_ms_at(60_000, Some(180_000_000)), 180_000);
    let before = Anchor {
        position_us: -5_000_000,
        advancing: false,
        ..anchor
    };
    assert_eq!(before.position_ms_at(0, None), 0);
}

#[test]
fn a_player_with_neither_title_nor_file_is_nothing_to_look_up() {
    let mut nothing = track("Artist", "  ", 1);
    assert!(nothing.is_nothing());
    nothing.url = Some(String::new());
    assert!(nothing.is_nothing(), "an empty url is no file");

    let mut file = nothing.clone();
    file.url = Some("file:///music/a.mp3".into());
    assert!(!file.is_nothing());
}
