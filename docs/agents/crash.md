# Crash watch

`koompi-crash-watch` (`dots/.local/bin/koompi-crash-watch`, user unit
`dots/.config/systemd/user/koompi-crash-watch.service`) follows the journal for
systemd-coredump's entries and raises one plain-worded toast per crashed program.
Clicking it runs `koompi-crash-diagnose`, which writes a report and asks the local
model about it. OMARCHY-AUDIT O30; the omarchy originals are
`bin/omarchy-crash-watch` and `bin/omarchy-agent-crash`.

## What the watcher captures

- Source: `journalctl --quiet --follow --lines=0 --output=json
  MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1 COREDUMP_UID=$UID`
  (`koompi-crash-watch:126-131`). The MESSAGE_ID is systemd-coredump's
  (systemd.journal-fields(7)); it is logged for every crash the handler saw, core
  kept or not (`Storage: none` entries included). Only this user's crashes match;
  a daemon's core is the sysadmin's.
- No privileges: systemd-coredump (261) runs its worker as the crashing user, so
  journald files the entry in `user-<uid>.journal`, which the user has an ACL on.
  The wheel/adm ACL on the system journal is not needed. `--lines=0` on the
  follow means a restart never re-announces a crash already dealt with.
- Read per entry: `COREDUMP_UID`, `COREDUMP_COMM`, `COREDUMP_PID`, `COREDUMP_EXE`,
  `COREDUMP_SIGNAL_NAME`. Nothing is stored; the watcher keeps one timestamp per
  program name in memory for the dedupe window.
- Filters, in order: numeric pid (an entry without one is logged and skipped),
  own uid, a `COREDUMP_ENVIRON` whose `XDG_RUNTIME_DIR` is not the watcher's own (a nested test session's crash, logged to stderr with program, pid and that dir; an entry with no environ or no such variable is still announced), a crash inside a terminal's scope (`COREDUMP_USER_UNIT` is `app-<id>-<n>.scope` with a terminal id, `terminal_ids` in the script) unless the crashed program is the terminal itself (logged to stderr; the program printed its death in the terminal, and agents' test suites abort capped processes there on purpose), `KOOMPI_CRASH_IGNORE` (extended regex on the executable's basename, or
  the 15-char comm when there is no path), its own `koompi-crash-*` tools, and
  one toast per program per `KOOMPI_CRASH_DEDUPE_SECONDS` (60). Only a delivered
  toast starts the window, so a send that failed does not hide a crash loop.
- The toast waits up to `KOOMPI_CRASH_NOTIFY_WAIT` (30 s) for
  `org.freedesktop.Notifications` to have an owner (NameHasOwner, not a Notify
  probe, so nothing gets D-Bus-activated) because a shell crash is the one that
  takes the server down. Then `koompi-notify-send -a KOOMPI -u normal
  "<App> closed unexpectedly" "Click to find out why. The check runs on this
  computer." --exec koompi-crash-diagnose <pid> <comm> <exe> <signal>`: four
  argv words, never a reparsed string (`koompi-notify-send`'s `koompi-exec-argv`
  hint). Normal urgency, so a crash in a background helper does not pin a toast.
  The signal name stays out of the text and reaches only the diagnose action.
- `<App>` is the `Name=` of the first `[Desktop Entry]` whose `Exec` binary
  (after any `env VAR=value` prefix) has the crashed program's name, searched in
  `$XDG_DATA_HOME/applications` then each of `$XDG_DATA_DIRS`; `Hidden=true`
  entries and the `Name=` of `[Desktop Action]` groups are ignored. With no
  match it is the program's name with its first letter capitalised
  (`chrome` becomes `Chrome`).
- `koompi-crash-watch --once --dry-run` reads the newest matching entry and
  prints the argv it would send; nothing is sent and the bus is not touched.
- Off switch: the unit has
  `ConditionPathExists=!%h/.local/state/koompi/toggles/crash-watch-off`. Touch
  the file to keep the watcher off across logins; nothing writes it yet.

## What the diagnosis may read

`koompi-crash-diagnose <pid> [comm] [exe] [signal]` gathers, read-only:

- `coredumpctl info --no-pager <pid>` (the stack trace when a core was kept, the
  command line, unit, cgroup). A rotated-away entry costs only that section.
- `journalctl --no-pager --output=short-iso --lines=200 _COMM=<comm> + _PID=<pid>`:
  the process's own lines from both journals.
- When the entry names a user unit (a `koompi-launch` scope, a user service):
  `journalctl --user --lines=200 --unit=<user unit>`.

It writes them, under a fixed set of questions, to
`$XDG_STATE_HOME/koompi/crash/<date>-<name>-<pid>.md` (directory 0700, file
0600: the command line can carry file names and arguments). Then it opens a
terminal (the `koompi-workbench` order: wezterm, kitty, konsole, foot) running
`koompi-crash-diagnose --ask <report>`, which streams the model's answer and
appends it to the same file under `## Diagnosis`. The model sees the first
`KOOMPI_CRASH_PROMPT_BYTES` (24000) of the report and is told when it was cut.

## The consent rule

The model is LiteRT-LM on `127.0.0.1:$KOOMPI_LITERT_PORT` (9379), the engine
the AI sidebar serves from (`scripts/ai/show-installed-litert-lm-models.sh`),
asked through its OpenAI-compatible `/v1/chat/completions`; `KOOMPI_CRASH_MODEL`
picks a served model, the first listed otherwise. That is the only address the
tool knows. Kiri is voice-to-text, and herdr, which `koompi-workbench` opens,
fronts cloud coding agents, so neither is where a crash report goes.

When `GET /v1/models` on that port fails (no server, no model imported, the
machine below The Floor with local chat off), the report is still written and
the tool gives a Consented refusal (`CONTEXT.md`): a critical toast "No local
model to diagnose the crash of <name>" whose body names the report path and
whose click opens it with `xdg-open`; exit 3. It never routes the report to a
remote model, and there is no flag that would make it. The user reading the
report and choosing where to paste it is the only way its contents leave the
machine.

## When Hyprland itself dies

A compositor death takes every window with it, and so far it also ended the
session. `koompi-session` (`dots/.local/bin/koompi-session`) is the launcher a
display manager runs. It keeps the desktop up with start-hyprland's watchdog
protocol: `--watchdog-fd`, with "vax" once Hyprland is up, "end" on a clean
exit, and "lock" and "unlock".

- **What a crash does.** Hyprland is up and then dies without "end". The
  launcher restarts it with the KOOMPI config, not in Hyprland's safe mode.
  Safe mode loads the stock example config, where Super+M (KOOMPI's media
  controls) exits the session.
  - A crash while the session is locked restarts with `--locked
    --locked-cmd "koompi-session --relock"`. That command waits for the
    shell's `quickshell:lock` shortcut, dispatches it, and falls back to
    `hyprlock` after 30 s.
  - Three crashes in ten minutes start safe mode. Five end the session.
  - A Hyprland that dies before "vax" is not restarted.
- **Another compositor.** `KOOMPI_HYPRLAND_BIN` names one to run instead of the
  Hyprland on PATH. It is on trial, and that Hyprland takes over by itself when
  the other one:
  - is missing or not executable: at once;
  - dies before "vax" twice in a row: the first time it is tried once more;
  - hangs, with no "vax" after 30 s: it gets SIGTERM, SIGKILL 5 s later, and no
    second try. Hyprland starts only once it is gone;
  - crashes three times in ten minutes, where Hyprland itself would go to safe
    mode.

  Hyprland then starts with the normal desktop and a crash count of its own, and
  locked if the lock was up. The rules above hold for it from there on. The
  session log has the reason ("... died twice before it was up, starting
  Hyprland instead"). The next login tries the other compositor again.
- **Another compositor, once.** `~/.local/state/koompi/other-compositor-once`
  holds the path of one to try for a single login. The launcher removes the file
  first, from the disk too, and starts Hyprland if it can't. The rules above
  hold, and Hyprland also takes over when:
  - nobody clicks "Keep it" within 90 s. The shell asks (`modules/koompi/trial`),
    and a black screen or a shell that never came up is a no. The seconds count
    from "vax" and stand while the session is locked;
  - "Go back" is clicked, in the question or later in the corner;
  - it crashes once;
  - it stops answering `hyprctl` for 15 s. The launcher asks every 5 s, and
    gives SIGTERM, then SIGKILL 5 s later. After the laptop slept, seen as a
    jump of the clock, the 15 s begin anew.

  The two talk through files: the launcher exports `KOOMPI_TRIAL` and writes the
  seconds that are left to `$KOOMPI_TRIAL.left` ("kept" after a yes), the shell
  writes `asked`, `keep` or `back` to `$KOOMPI_TRIAL.answer`. As long as the
  seconds still come after a click, it says the click again.
- **Services.** Before each start the launcher stops `graphical-session.target`
  if it is still up, after a crash or from an earlier login into the same user
  manager. Otherwise the target that `execs.lua` starts brings nothing back: the
  portal keeps the old compositor's address, so no screen sharing, and hypridle
  gives up after five tries, so no idle lock after a logout. After a crash it
  came back only because its core dump took longer than the restart. What still
  runs after 10 s is killed. The crash watcher has no `PartOf` and lives through
  it, to announce the crash. The user manager is one for all logins of a person:
  while the compositor it names (`HYPRLAND_INSTANCE_SIGNATURE`) lives, a second
  login leaves its services alone. Each question to the manager has a limit, so
  one that hangs only delays the start.
  `tests/test_session_services.sh` runs it against a user manager of its own.
- **Isolation.** Hyprland runs in a session of its own, with no controlling
  terminal and SIGINT/SIGQUIT at their defaults.
  - Under SDDM the whole desktop used to be tty1's foreground process group.
    Hyprland 0.57 exits cleanly on SIGTERM only, so one SIGINT or hangup on
    tty1 killed everything with no cleanup.
  - The launcher logs SIGINT, SIGHUP and SIGQUIT and ignores them. On SIGTERM
    it stops Hyprland, killing it after 10 s. Killing the launcher takes
    Hyprland with it (`setpriv --pdeathsig`).
- **Log.** Each session writes `$XDG_STATE_HOME/koompi/sessions/session-<date>-<pid>.log`,
  and the newest ten are kept. It holds every start, how each Hyprland ended
  ("killed by SIGKILL", "exited with status 0 (up: 1, clean exit: 1, ...)"),
  and the stderr of everything Hyprland launched. SDDM's
  `~/.local/share/sddm/wayland-session.log` is truncated at every login, which
  is how the evidence of the 2026-11-03 crashes was lost.
- **Realtime.** Off unless `KOOMPI_HYPRLAND_RT=1`. A realtime Hyprland that
  runs 200 ms without blocking (RLIMIT_RTTIME) is SIGKILLed by the kernel,
  with no core and no log line.
- **Fallback.** `KOOMPI_SESSION_WATCHDOG=0`, any argument, or a missing
  `setsid`/`setpriv`/`mkfifo` makes the launcher exec `start-hyprland` as before.
- **Test.** `tests/test_session_watchdog.sh` drives the launcher against a fake
  Hyprland, `tests/test_trial_login.sh` a trial with real ones, nested, and
  `tests/test_trial_question.sh` the shell's question.
