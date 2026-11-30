//! What a lookup sends, and how each answer the service can give is read.

use std::time::Duration;

use koompi_lyrics::online::{answer, args, ENDPOINT, USER_AGENT};
use koompi_lyrics::{Answer, FetchError, Query, Track};

fn query(album: Option<&str>, seconds: Option<i64>) -> Query {
    Query {
        title: "ចម្រៀង & more".into(),
        artist: "ស៊ីន ស៊ីសាមុត".into(),
        album: album.map(str::to_owned),
        seconds,
    }
}

/// The `name=value` pairs a run of `args` sends.
fn fields(args: &[String]) -> Vec<&str> {
    args.windows(2)
        .filter(|pair| pair[0] == "--data-urlencode")
        .map(|pair| pair[1].as_str())
        .collect()
}

#[test]
fn a_lookup_sends_the_title_first_artist_album_and_length_and_nothing_else() {
    let sent = args(&query(Some("Album"), Some(213)), Duration::from_secs(10));
    assert_eq!(
        fields(&sent),
        [
            "track_name=ចម្រៀង & more",
            "artist_name=ស៊ីន ស៊ីសាមុត",
            "album_name=Album",
            "duration=213",
        ]
    );
    assert_eq!(sent.last().map(String::as_str), Some(ENDPOINT));
    assert_eq!(sent.iter().filter(|arg| arg.starts_with("https://")).count(), 1, "one host");
}

#[test]
fn an_unknown_album_or_length_is_left_out_not_sent_empty() {
    let sent = args(&query(None, None), Duration::from_secs(10));
    assert_eq!(fields(&sent), ["track_name=ចម្រៀង & more", "artist_name=ស៊ីន ស៊ីសាមុត"]);
}

#[test]
fn curl_reads_no_rc_file_uses_https_only_and_stops_at_the_timeout() {
    let sent = args(&query(None, None), Duration::from_secs(10));
    assert_eq!(sent[0], "-q", "-q only works as the first argument");
    let after = |flag: &str| {
        let at = sent.iter().position(|arg| arg == flag).expect(flag);
        sent[at + 1].as_str()
    };
    assert_eq!(after("--proto"), "=https");
    assert_eq!(after("--max-time"), "10");
    assert_eq!(after("--user-agent"), USER_AGENT);
    assert!(sent.iter().any(|arg| arg == "--get"));
    assert!(!sent.iter().any(|arg| arg == "--data" || arg == "-d"), "no value read as @file");
}

#[test]
fn the_user_agent_names_the_program_and_nothing_about_the_machine() {
    let expected = format!(
        "koompi-lyrics/{} (https://github.com/koompi/koompi-desktop)",
        env!("CARGO_PKG_VERSION")
    );
    assert_eq!(USER_AGENT, expected, "the same string on every install");
}

fn track(title: Option<&str>, artists: &[&str], album: Option<&str>, length_us: Option<i64>) -> Track {
    Track {
        bus_name: "org.mpris.MediaPlayer2.test".into(),
        title: title.map(str::to_owned),
        artists: artists.iter().map(|&artist| artist.to_owned()).collect(),
        album: album.map(str::to_owned),
        length_us,
        url: Some("file:///home/me/private/a.mp3".into()),
    }
}

#[test]
fn a_query_takes_the_first_artist_and_whole_seconds_within_what_the_service_accepts() {
    let query = Query::of(&track(Some(" Song "), &["First", "Second"], Some("Album"), Some(212_600_000)));
    assert_eq!(
        query,
        Some(Query {
            title: "Song".into(),
            artist: "First".into(),
            album: Some("Album".into()),
            seconds: Some(213),
        })
    );

    let long = Query::of(&track(Some("Mix"), &["DJ"], None, Some(4_000 * 1_000_000))).unwrap();
    assert_eq!(long.seconds, None, "the service takes 1 to 3600 seconds");
    let blank_album = Query::of(&track(Some("Song"), &["A"], Some("  "), None)).unwrap();
    assert_eq!(blank_album.album, None);
}

#[test]
fn a_track_without_a_title_and_an_artist_cannot_be_looked_up() {
    assert_eq!(Query::of(&track(None, &["Artist"], None, None)), None);
    assert_eq!(Query::of(&track(Some("Song"), &[], None, None)), None);
    assert_eq!(Query::of(&track(Some("Song"), &["  "], None, None)), None);
}

fn reply(body: &str, code: u16) -> Vec<u8> {
    format!("{body}\n{code}").into_bytes()
}

#[test]
fn synced_lyrics_are_preferred_and_plain_ones_taken_when_there_are_none() {
    let both = r#"{"id":1,"trackName":"Song","instrumental":false,"plainLyrics":"one\ntwo","syncedLyrics":"[00:01.00]one\n[00:02.00]two"}"#;
    assert_eq!(
        answer(&reply(both, 200)).unwrap(),
        Answer::Found("[00:01.00]one\n[00:02.00]two".into())
    );
    let plain = r#"{"plainLyrics":"សួស្តី\nលា","syncedLyrics":null}"#;
    assert_eq!(answer(&reply(plain, 200)).unwrap(), Answer::Found("សួស្តី\nលា".into()));
}

#[test]
fn an_instrumental_or_a_404_is_no_lyrics() {
    let instrumental = r#"{"instrumental":true,"plainLyrics":null,"syncedLyrics":null}"#;
    assert_eq!(answer(&reply(instrumental, 200)).unwrap(), Answer::NotFound);
    let blank = r#"{"plainLyrics":"  ","syncedLyrics":""}"#;
    assert_eq!(answer(&reply(blank, 200)).unwrap(), Answer::NotFound);
    let missing = r#"{"message":"Failed to find specified track","name":"TrackNotFound","statusCode":404}"#;
    assert_eq!(answer(&reply(missing, 404)).unwrap(), Answer::NotFound);
}

#[test]
fn any_other_status_or_an_unreadable_body_is_a_failure_not_an_answer() {
    for code in [400, 429, 500, 503] {
        assert!(matches!(answer(&reply("{}", code)), Err(FetchError::Status(c)) if c == code));
    }
    assert!(matches!(answer(&reply("<html>", 200)), Err(FetchError::Unreadable(_))));
    assert!(matches!(answer(b"no status"), Err(FetchError::Unreadable(_))));
    assert!(matches!(answer(b""), Err(FetchError::Unreadable(_))));
}
