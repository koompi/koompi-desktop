# Migrations

`koompi-migrate` (`dots/.local/bin/koompi-migrate`, sourcing
`dots/.local/share/koompi/libexec/migrate-lib.sh`) does two unrelated jobs.
The plain sync (`koompi-migrate --apply`) copies the KOOMPI-owned code trees from the
packaged defaults into an existing `$HOME`.
Migrations are the other job: one-off scripts under `sdata/migrations/` that repair
per-user state a default change cannot reach.
This page is about the second.
It keeps omarchy's model (`agents/skills/migrations.md:9-32`: per-user markers, idempotent,
run as the user, login-time notifier) and drops what we do not have: `$OMARCHY_PATH`,
the `omarchy-pkg-*` helper family, the 4.0 upgrade special case.

## Migration or default change?

Change the default when the fix lives in a file the sync already owns:
anything under `dots/.config/quickshell/koompi/` or `dots/.config/hypr/hyprland/`, and
`config.json` defaults, which `koompi-migrate` merges three-way (user values win).
Every existing user picks it up at their next `koompi update`, with no extra code.
Both routes deliver the code trees: the git route copies them through `./setup update`, and a
packaged update that the packages deliver runs `koompi-migrate --apply` once the upgrade has landed.

Write a migration only when the state is outside those trees or the change is not a
plain overwrite: a file the sync never touches (`~/.config/hypr/custom/`, `hypridle.conf`,
`~/.config/koompi/`), a rename or move, a symlink to relink, a stale user unit to disable,
a value to rewrite in place rather than replace.
If you cannot say which per-user state the script repairs, it is a default change.

## Filename: `<unix-ts>-<slug>.sh`

`koompi-migrate new <slug>` writes the skeleton with the current `date +%s` into
`sdata/migrations/` (`migrate-lib.sh`, `new_migration`).
It refuses outside a checkout: an installed `/usr/bin/koompi-migrate` has no
`sdata/migrations/` three directories up.

The timestamp is there for two reasons.
Glob order runs migrations lexically, and same-width unix timestamps sort chronologically,
so order is the order they were written (`koompi-migrate`, `pending_migrations`).
The filename is also the completion marker: `~/.local/state/koompi/migrations/<filename>`
exists once that user has run it.
Renaming a shipped migration makes it run again for everyone.
Omarchy names the file from the last commit date (`bin/omarchy-dev-add-migration:34`);
we use the current time, which is what the author has in hand before committing.
The slug is lowercase words joined by hyphens, and says what the script fixes.

## Rules for the script body

- Mode `0644`, no shebang: the runner executes it with `bash -euo pipefail`
  (`koompi-migrate`, the `run` branch), so an unset variable or a failed command
  aborts it.
  Keep `# shellcheck shell=bash` on line one so the tree's shellcheck run knows the dialect.
- Idempotent.
  Markers are per user, so a machine-wide repair runs once per user on the machine;
  check the state before touching it and exit 0 when nothing is left to do.
- Per-user only, as the user.
  No `sudo`, no prompts: the login notifier opens a terminal, but `koompi update` runs
  migrations in its own output with nobody watching for a password.
- Never load-bearing.
  A migration must not be the only thing that makes a fresh install work: `/etc/skel` and
  the packaged defaults carry new users, and a migration only catches existing ones up.
  If a new install would break without the migration, the fix belongs in the defaults.
- Never restart the shell or Hyprland.
  `koompi update` reloads after migrations; the login-time run already runs current code.
- There is no "retry later": exit 0 writes the marker, and a non-zero exit fails `koompi update` and blocks every later migration.
  A migration that needs something not yet on disk (`1791564120-koompi-icons-theme.sh` needs the theme) exits 0 and says why;
  the code the sync owns has to apply the same change itself once the thing lands (`switchwall.sh` does for the icon theme).
  One exception: `1797010853-monitor-rules-by-description.sh` exits 1 without a Hyprland session, on purpose, because only the running
  compositor can tell which display is on a port. Run from a TTY, that update fails and the migration waits for a run inside the session.
- A failing migration stops the run and leaves later ones pending; the user sees
  `FAILED <name>`.
  Exit non-zero on a real failure, not on "nothing to do".

## Where they come from

`koompi-migrate` reads every source the machine has, and a name found in more than one is one migration:

- `/usr/share/koompi/migrations`, where the `koompi-shell` package installs `sdata/migrations`.
- The checkout `./setup` recorded in `~/.local/state/koompi/repo-path`, the file `koompi update` reads to find the checkout it pulls.
- The checkout the running copy sits in, when it is run from a clone.

A packaged machine whose `koompi update` falls back to a checkout (the `[koompi]` repo is not published yet) has the first two.
`KOOMPI_MIGRATE_MIGRATIONS_DIR` replaces all of them; the tests use it.
A staged package tree (`makepkg`'s `pkgdir`) works as it stands, because the copy in its `bin/` also looks in `../share/koompi/migrations` and `../lib/koompi`.

## How they reach the user

`koompi-migrate run` applies every pending migration in order and writes the marker
after each success.
`koompi-migrate --pending` lists them (exit 0 if any, 1 if none).

`koompi update` on a packaged install that the packages deliver first runs `koompi-migrate --apply` (the sync), right after the upgrade.
It sets `KOOMPI_MIGRATE_NO_RELOAD` for it, so the sync still pauses Hyprland's autoreload while it writes but leaves the reload to the update, which comes once and last.
A failing sync fails the update on the spot, as a failing `./setup update` does on the git route: no migrations, no reload.
The git route and the fallback to the checkout never call it, because `./setup update` has copied the trees.

`koompi update` then runs `koompi-migrate run` on every route, in its own output: after the packages or the checkout are in place, and before it reloads the shell.
On the git route it tells `./setup update` not to reload on its own (`KOOMPI_SETUP_NO_RELOAD`), so the reload still comes last.
A failing migration does not stop the reload, because a migration is never load-bearing.
It does fail the update: the output says which one failed, the update exits 1 instead of printing that it is up to date, and the failed migration and the ones after it stay pending.
`koompi update --dry-run` says it would sync, lists what is pending, and runs nothing.
`./setup update` on its own does not run migrations.

At login, `koompi-migrate-notify.service` (`dots/.config/systemd/user/`) runs
`koompi-migrate notify`: with nothing pending it exits; otherwise it waits for the shell to
own `org.freedesktop.Notifications` and sends a toast through `koompi-notify-send`
whose `--exec` opens the first terminal `variables.lua` prefers, running
`koompi-migrate run --hold`.
That toast is how anything `koompi update` left pending is offered again, and how a machine updated by `./setup update` alone catches up.
Login is the only other trigger, and the unit's comment says why.

## Worked example

Say `hypridle.conf` used to be copied from skel with a `lock_cmd` that pointed at a
script we have since renamed.
The sync never touches `hypridle.conf` (it is machine-tuned), so a default change
reaches only new users.

```sh
$ dots/.local/bin/koompi-migrate new hypridle-lock-cmd
/home/me/workspace/koompi-desktop/sdata/migrations/1787652228-hypridle-lock-cmd.sh
```

Body:

```bash
# shellcheck shell=bash
# hypridle.conf seeded before 2026-08 names the old koompi-lock path; point it at
# koompi-session lock. Machine-tuned file, so the sync never rewrites it.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hypridle.conf"
[[ -f "$conf" ]] || exit 0
grep -q 'lock_cmd = koompi-lock' "$conf" || exit 0
sed -i 's|lock_cmd = koompi-lock|lock_cmd = koompi-session lock|' "$conf"
echo "hypridle.conf: lock_cmd now koompi-session lock"
```

Second run: the `grep -q` fails, exit 0, nothing rewritten.
A user without the file: exit 0.
Test it against a throwaway home before committing:

```sh
HOME=$(mktemp -d) bash -euo pipefail sdata/migrations/1787652228-hypridle-lock-cmd.sh
```

To rerun one locally, remove its marker and run the migrator again:

```sh
rm ~/.local/state/koompi/migrations/1787652228-hypridle-lock-cmd.sh
koompi-migrate run
```

`tests/test_migrate_pending_run.sh` covers ordering, markers and the stop-on-failure
rule; `tests/test_migrate_delivery.sh` covers `new`, `notify`, `refresh` and the
autoreload guard.
