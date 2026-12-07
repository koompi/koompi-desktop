# W1N: native code, dead crates out, three shelld bugs fixed

Contract: `.work/jobs/CONTRACT.md`. Evidence: `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/C.md` (C1-C22), `C-G.md` (the global menu fork), `C-I.md` (the installer fork). Handoff dir: `/home/userx/.tmp/W1N-handoff/`.

## Your IDs

Part 1, fixes, each with a test that fails without it:
- **C14** shelld's `hyprland` service refetches everything on any event it does not know, and re-sends identical snapshots. The swipe plugin's per-pixel event costs 8 queries and a 48 KB file read each time (`shell-services/hyprland/src/event.rs:122`).
- **C15** when a service goes down, its reason is recorded nowhere (shelld, `services/ShellServices.qml:143`). Record it where someone looking at a broken Wi-Fi list would find it (the shell log, the wire), not on screen.
- **C16** with no shelld binary the shell forks every 3 s forever, and its in-tree fallback path resolves to `/home/shell-services/...` (`ShellServices.qml:22,177`).

Part 2, delete:
- **C1** `audiod/` and the `audio` crate (decided D1, 2026-10-15). This ends `test_audiod_no_socket.sh` and `test_shell_services.sh` failing in every suite: delete the first with it, and make the second pass on what remains. The founder's machine has a pacman package named `koompi-audio`: find out whether it is this crate's and say what a user is left with.
- **C2** the `tray` and `notifications` crates (decided D3, 2026-10-16).
- **C4** daemon commands the shell never sends; **C11** wire fields no QML reads; **C12** public API nothing calls; **C13** Cargo dependencies no source uses. Grep the Zig CLI (`cli/`), scripts and tests too before you call a command unsent.
- **C8, C9, C10** the daemon's second copies of the battery thresholds, the power-saving factor and the brightness multiplier. The QML owns each; behaviour on screen must not change (a test shows the QML's value is the one applied).
- **C20, C21, C22** PROTOCOL.md and the ~100 Rust comments that cite QML that is gone, and the stale test and crate comments. Fix a citation to point at what is there now, or drop it; do not invent one.
- **C-G3 to C-G9** global menu leftovers. C-G8 (one name for the binary): every place that starts or installs it changes with it, and an existing user's installed old name must not be left running beside the new one; if that needs more than a rename plus a migration, leave C-G8 and report.
- **C-I3, C-I4** dead installer strings and states (`installer/src/`), checked with the installer's own `zig build test` through `heavy.sh`.

## Yours

`shell-services/**` except `shell-services/session/`; `audiod/**`; `globalmenu/**`; `installer/src/**`, `installer/tests/**`; `dots/.config/quickshell/koompi/services/ShellServices.qml`; the tests of these (`tests/test_audiod_no_socket.sh`, `tests/test_shell_services.sh`, `tests/test_shelld*`, `tests/test_globalmenu*`, and any test whose only subject you delete). Lines elsewhere that only name what you delete (setup build steps, PKGBUILD entries, docs rows) per the contract.

## Not yours, though close

- The `session` crate (`shell-services/session/`): Part 3, decision 17. Leave it whole, and its workspace entry.
- `installer/src/post_install.sh`, `tests/test_grub_quiet.sh` (C-I1): kept until the Omarchy plan's G1.
- C3, C5-C7 (one owner per fact on the wire), C17-C19, C23, C-G1 (fold the global menu into shelld), C-G2 (the lead did it), C-I5 to C-I11: later waves.
- `sdata/install/setups/system.sh` and `globalmenu.sh` subshells (bug 5) belong to W1Y; you may delete lines there that only build what you delete, and C-G9's comment.

## Proof the lead will want

- `cargo build --workspace`, `cargo test --workspace`, `cargo clippy --workspace -- -D warnings` in `shell-services/` and `globalmenu/` (each through `heavy.sh`), before and after, with their last lines.
- `test_shell_services.sh`, `test_shelld*`, the ShellServices-reading QML tests (`grep -l ShellServices tests/*.sh`), passing.
- Line counts: `git diff --stat <base>..HEAD | tail -1`.
- For C14: the event count and queries per swipe event before and after, from a test.
- How the live machine gets the new shelld: say which `setup` step builds and installs it, so the lead's deploy rebuilds it.
