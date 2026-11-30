//! Every form of LRC the parser takes, and the current line it gives for a position.

use koompi_lyrics::lrc::parse;
use koompi_lyrics::Line;

fn timed(t_ms: i64, text: &str) -> Line {
    Line {
        t_ms: Some(t_ms),
        text: text.into(),
    }
}

fn untimed(text: &str) -> Line {
    Line {
        t_ms: None,
        text: text.into(),
    }
}

#[test]
fn hundredths_and_thousandths_are_both_milliseconds() {
    let lyrics = parse("[00:01.50]centi\n[00:02.250]milli\n[01:03]whole\n[00:04.5]tenth\n");
    assert!(lyrics.synced);
    assert_eq!(
        lyrics.lines,
        [
            timed(1_500, "centi"),
            timed(2_250, "milli"),
            timed(4_500, "tenth"),
            timed(63_000, "whole"),
        ]
    );
}

#[test]
fn several_tags_on_one_line_repeat_it_and_the_output_is_sorted_by_time() {
    let lyrics = parse("[00:30.00]verse\n[00:10.00][00:40.00]chorus\n");
    assert_eq!(
        lyrics.lines,
        [timed(10_000, "chorus"), timed(30_000, "verse"), timed(40_000, "chorus")]
    );
}

#[test]
fn a_positive_offset_shows_every_line_sooner_and_a_negative_one_later() {
    let sooner = parse("[offset:+500]\n[00:02.00]a\n[00:00.20]b\n");
    assert_eq!(sooner.lines, [timed(0, "b"), timed(1_500, "a")]);

    let later = parse("[offset:-250]\n[00:02.00]a\n");
    assert_eq!(later.lines, [timed(2_250, "a")]);
}

#[test]
fn other_headers_are_ignored_and_never_shown() {
    let lyrics = parse("[ar:Artist]\n[ti:Title]\n[al:Album]\n[by:someone]\n[length: 03:00]\n[00:01.00]only line\n");
    assert_eq!(lyrics.lines, [timed(1_000, "only line")]);
}

#[test]
fn a_timed_blank_line_is_kept_as_a_rest() {
    let lyrics = parse("[00:01.00]sing\n[00:05.00]\n[00:09.00] again \n");
    assert_eq!(
        lyrics.lines,
        [timed(1_000, "sing"), timed(5_000, ""), timed(9_000, "again")]
    );
}

#[test]
fn crlf_and_a_byte_order_mark_read_like_plain_newlines() {
    let lyrics = parse("\u{feff}[ti:t]\r\n[00:01.00]one\r\n[00:02.00]two\r\n");
    assert_eq!(lyrics.lines, [timed(1_000, "one"), timed(2_000, "two")]);
}

#[test]
fn a_file_with_no_time_tags_is_plain_lyrics_in_order() {
    let lyrics = parse("\u{feff}\n[ar:Artist]\nfirst\r\n\nsecond\n[Chorus]\n\n");
    assert!(!lyrics.synced);
    assert_eq!(
        lyrics.lines,
        [untimed("first"), untimed(""), untimed("second"), untimed("[Chorus]")]
    );
    assert_eq!(lyrics.index_at(10_000), -1);
    assert_eq!(lyrics.next_after(0), None);
}

#[test]
fn a_malformed_tag_drops_its_line_from_synced_lyrics() {
    let lyrics = parse(
        "[00:01.00]good\n[0x:02.00]bad digits\n[00:75.00]bad seconds\n[00:03.0000]bad fraction\n[00:04.00]also good\nno tag at all\n",
    );
    assert_eq!(lyrics.lines, [timed(1_000, "good"), timed(4_000, "also good")]);
}

#[test]
fn khmer_and_other_scripts_come_through_untouched() {
    let khmer = "ខ្ញុំស្រលាញ់អ្នក";
    let mixed = "សួស្តី 你好 مرحبا";
    let lyrics = parse(&format!("[00:01.00]{khmer}\n[00:02.00]{mixed}\n"));
    assert_eq!(lyrics.lines, [timed(1_000, khmer), timed(2_000, mixed)]);

    let plain = parse(&format!("{khmer}\n{mixed}\n"));
    assert_eq!(plain.lines, [untimed(khmer), untimed(mixed)]);
}

#[test]
fn the_current_line_before_on_and_after_a_line() {
    let lyrics = parse("[00:01.00]one\n[00:02.00]two\n[00:03.00]three\n");
    assert_eq!(lyrics.index_at(0), -1, "before the first line");
    assert_eq!(lyrics.index_at(999), -1);
    assert_eq!(lyrics.index_at(1_000), 0, "on the first line");
    assert_eq!(lyrics.index_at(1_999), 0, "between the first and second");
    assert_eq!(lyrics.index_at(2_000), 1);
    assert_eq!(lyrics.index_at(60_000), 2, "after the last line");

    assert_eq!(lyrics.next_after(0), Some(1_000));
    assert_eq!(lyrics.next_after(1_000), Some(2_000));
    assert_eq!(lyrics.next_after(3_000), None);
}

#[test]
fn the_current_line_follows_the_offset_not_the_tag() {
    let lyrics = parse("[offset:+500]\n[00:01.00]one\n[00:02.00]two\n");
    assert_eq!(lyrics.index_at(499), -1);
    assert_eq!(lyrics.index_at(500), 0, "the tag says 1.0 s, the offset 0.5 s sooner");
    assert_eq!(lyrics.index_at(1_499), 0);
    assert_eq!(lyrics.index_at(1_500), 1);
}
