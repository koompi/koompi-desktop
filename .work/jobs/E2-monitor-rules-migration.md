# E2. Old port-keyed monitor rules, migrated once (roadmap item 8, first half)

Rules: `jobs/CONTRACT.md`. Read `docs/agents/migrations.md` first: this is a migration under `sdata/migrations/`, made with `koompi-migrate new <slug>`.

## The fault

`koompi-displays` has keyed rules by the display's description since 2026-10-08 (`desc:<description>`; see `JQ_KEYS` and `rules_program` in `dots/.local/bin/koompi-displays`). Rules written before that name a port. The founder's `~/.config/hypr/monitors.lua` (written 2026-08-29) is:

```
hl.monitor({ output = "eDP-1",    mode = "1920x1200@60", position = "0x1080", scale = 1 })
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "0x0",    scale = 1 })
```

(The real file has one key per line, in the layout `koompi-displays` writes.) Any screen plugged into HDMI-A-1, such as a 40-inch 4K TV, gets 1080p at scale 1, because `display_scale.lua`'s `is_named` sees a rule and leaves it alone. The external display seen on that port so far is "WAM HDMI 18250023"; the panel is "BOE 0x0CE0".

There is also a trap: today, the first rate or scale change made while some other screen is on HDMI-A-1 saves that screen's current state under its own `desc:` key, which makes the wrong scale permanent. The migration must turn the port rules into `desc:` rules or drop them, so this cannot happen.

## What to build (decided by the lead with Fable, 2026-12-12)

1. **Back up `monitors.lua` first,** the way earlier migrations back up what they change (see `~/.local/state/koompi/backups/migrate-*` and `migrate-lib.sh`).
2. **For each rule whose `output` is a port name** (not `desc:`):
   - If a display is connected on that port, it has a description that `koompi-displays` would use as a key (the same unique-prefix rule as `JQ_KEYS`'s `rule_key`), and the rule's mode is that display's native mode, rewrite `output` to `desc:<description>`. Keep every other key.
   - Internal panels (`eDP-*`, `LVDS-*`, `DSI-*`) go to `desc:` too when connected, so there is one key scheme.
   - Otherwise, drop the rule, so `display_scale.lua` decides. The cost is placing that screen once more by hand.
   - Do not add a later hook that converts a rule when a display appears: it would stamp an August rule onto whatever arrives.
3. **Native mode:** check what `hyprctl monitors all -j` gives on Hyprland 0.57 (`availableModes`; is the first entry the preferred one?). Say what you found and how you decided. If it cannot be known, convert only on an exact width, height and refresh match with the display's largest mode.
4. **No session, no change.** Without a reachable Hyprland (`hyprctl` fails or there is no signature), the migration must not drop anything and must stay pending, so it runs again at the next login. Check how `koompi-migrate` treats a non-zero exit before you rely on it.
5. **Write the result** in the format `koompi-displays` writes, so a later `koompi-displays` save reads it back (`rules_program` parses `hl.monitor({ ... })` blocks with one key per line). Keep the generated header line.
6. Do not touch `dots/.local/bin/koompi-displays`: job E3 owns it. Duplicating the small key rule in the migration is acceptable; name the duplicate in your report.

## Owns

- the new `sdata/migrations/<ts>-<slug>.sh`;
- its test;
- a line in `docs/agents/migrations.md` if that page lists migrations.

## Done means

- A test with a stub `hyprctl` (see `tests/displays-hyprctl` and `tests/displays-monitors.json`) and a temp HOME covering:
  - the founder's file with the WAM connected becomes two `desc:` rules;
  - the same file with nothing on HDMI-A-1 keeps the panel (as `desc:`) and drops the HDMI rule;
  - a 4K TV on HDMI-A-1 drops the HDMI rule;
  - no Hyprland changes nothing and stays pending;
  - a file that already has only `desc:` rules is left byte for byte.
- The test fails without the migration. `test_migrations_installed`, `test_displays_*` and the static tests pass.
- Report what the founder's file becomes if the WAM is unplugged when he updates, which is likely.
