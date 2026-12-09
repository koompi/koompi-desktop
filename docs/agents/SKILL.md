---
name: koompi
description: Where a change to koompi-desktop belongs before writing it - a stock `koompi <cmd>`, a per-user Hyprland tweak, a theme change, a lifecycle hook, a migration for existing users, an AI or plugin feature, crash or factory-reset handling. Use before adding a script, command, config edit or migration in this repo.
---

# Working on koompi-desktop

For an AI agent editing this repo. Read `UPSTREAM.md` and `CONTEXT.md` first; they're
not restated here.

## Decision tree

**Is it a stock `koompi <cmd>`?**
Check `cli/src/main.zig`'s `commands` array before writing a new script — it's the
canonical list, and `koompi help` / `koompi <cmd> --help` print straight from it. There
is no `omarchy commands`-style introspection here; the array *is* the registry. If the
capability fits an existing command's helper script, extend that script rather than
adding a new top-level command.

**Is it a per-user tweak to Hyprland behavior?**
Edit `~/.config/hypr/custom/*.lua`, never `dots/.config/hypr/hyprland/*.lua`. `custom/`
is user-owned and `koompi-migrate` never touches it; `hyprland/` is package-owned and
gets resynced on every install/update, so an edit there is silently overwritten. See
`docs/agents/hyprland.md`.

**Is it a color/theme change?**
Use `koompi theme {regenerate,mode}` — don't hand-edit generated color
files or call `matugen`/`switchwall.sh` directly from a new script. See
`docs/agents/theming.md`.

**Is it a reaction to a lifecycle event (theme change, post-update)?**
Use a hook: `koompi-hook <event>` (`koompi hook`) runs the user's scripts in
`~/.config/koompi/hooks/<event>/`. Four events fire today, each from one call site:
`theme-set`, `post-update`, `battery-low` and `battery-critical`. Read
`docs/agents/hooks.md` before adding a fifth; an event you want that is not there
probably needs a real feature request, not a new call site.

**Is it a fix for state an existing user already has (a renamed path, a stale file)?**
A default change reaches only new users. Read `docs/agents/migrations.md` before writing
one under `sdata/migrations/`; `koompi-migrate new <slug>` writes the skeleton.

**Is it a self-contained extension someone shouldn't have to fork the shell for?**
Check `docs/agents/plugins.md`. Two unrelated things share the name: `plugins/` is a
Hyprland gesture plugin in C++, and the shell-widget plugin is a proof of concept with
one slot, the bar's clock (`PluginSlot`, `koompi plugin clone koompi.clock`). Nothing
else can be forked that way yet.

**Is it a port of an upstream (end-4) fix?**
See `docs/agents/contributing.md` for the manual port workflow — there's no
`git merge` path.

**None of the above?**
Read `docs/navigation.md` and `docs/conventions.md` before adding a new surface or
naming something — they fix the shell's UX and naming model, and disagreeing with them
without updating them first is a defect, not a variant.

## Which branch a machine follows

Installed machines track `main`; day-to-day work happens on `dev` and lands on `main` by PR.
`install.sh` clones `main`, and `KOOMPI_REF` picks another branch.
A re-run of the one-liner repoints an existing checkout at the tracked branch, fetch refspec included.

`prod-hd`, the old release line, is retired.
`./setup update` moves a *managed* checkout off it onto `main`: a clean tree on `prod-hd`, an `origin` that is the KOOMPI repo, and no commit `origin/main` does not already have.
Anything else, such as a dirty tree, one local commit or a fork, is left exactly where it is, with the reason on one line.
A checkout already on `main` loses any leftover `prod-hd` fetch refspec, which would fail every fetch once the branch is deleted.
The name lives in one place, `RETIRED_BRANCH` in `sdata/install/update.sh`.
A machine on `prod-hd` runs its old updater first, which only pulls `prod-hd`; the move happens in the re-exec from the pulled tree.
The branch was deleted on GitHub on 2026-12-09, when no machine followed it any more; a checkout still on it can only recover by re-running the one-liner.
The repository keeps two branches, `dev` for work and `main` for installs.

An update also re-runs itself once from the tree it just pulled, so a change to installer
logic takes effect on the run that pulls it rather than the one after. If you are writing
something that must not happen twice in one update, `KOOMPI_UPDATE_REEXEC=1` is set in the
second pass.

## Ownership quick reference

| Path | Owner | Never edit if |
| --- | --- | --- |
| `dots/.config/hypr/custom/**` | user | — (this is the user's slot) |
| `dots/.config/hypr/hyprland/**` | package | you want a change to survive an update |
| `dots/.config/quickshell/koompi/**` | package (KOOMPI fork of end-4) | you're not porting an upstream change or making a deliberate KOOMPI edit — see `UPSTREAM.md` |
| `cli/src/main.zig` | KOOMPI-original | never — this is the one place new commands register |
| `installer/`, `sdata/dist-arch/` | KOOMPI-original | — |

## Ground truth over convention

Where any doc under `docs/agents/` disagrees with the code, the code is the defect —
same rule as `docs/navigation.md`. Grep before you claim something exists.
