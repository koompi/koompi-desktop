# D1: the power key opens the session screen

Contract: `.work/jobs/CONTRACT.md`. Handoff dir: `/home/userx/.tmp/D1-handoff/`.

## Why

A tap on a laptop's power key powers the machine off at once and loses unsaved work. Nothing in this tree handles the key, so logind's default `HandlePowerKey=poweroff` applies. The lead checked:
- `git grep -nE 'XF86PowerOff|HandlePowerKey' -- dots sdata installer` finds nothing;
- the live machine has no `/etc/systemd/logind.conf.d/`.

Omarchy does it this way: logind ignores the key, and the key opens their System menu.

## The job

- **A tap** of the power key, unlocked, opens the existing session screen. That is the same screen Ctrl+Alt+Delete opens (`keybinds.lua:67`, `hl.dsp.global("quickshell:sessionToggle")`, `modules/koompi/sessionScreen/SessionScreen.qml`). A second tap closes it, like the toggle.
- **Ship a logind drop-in** with `HandlePowerKey=ignore`. Put it where the koompi skill says system defaults live: `sdata/dist-arch/koompi-sysdefaults/files/etc/...` for the package, and the route `./setup` uses for the same file. Leave `HandlePowerKeyLongPress` at logind's default, and say what it is. A long hold still powers off in firmware.
- **While the screen is locked**, a tap does nothing visible: it must not open anything over the lock and must not power off. Check what the lock screen offers and say so.
- **During the 10 seconds after login** and in the safe-mode session, say what a tap does. With the drop-in it is ignored until the bind exists, which is acceptable; say so.
- **Docs:** `docs/navigation.md` gets the key in its table, and the tour or keyboard help gets it if it lists power keys.

## Owns

`dots/.config/hypr/hyprland/keybinds.lua` (one bind), the logind drop-in and its install lines in `sdata/**` and `setup`, `docs/navigation.md` (the row), and a new test.

## Done when

- A nested Hyprland test sends `XF86PowerOff` and sees the session screen open, then sends it again and sees it close. This mirrors how existing tests drive the session screen (`grep -l sessionToggle tests/*.sh`). The test fails without your bind.
- A static test checks that the drop-in exists with `HandlePowerKey=ignore`, and that both setup and the package install it.
- The report gives the exact sudo commands the founder runs to install the drop-in on the live machine and apply it without logging out (logind reload, or say a reboot is needed).
