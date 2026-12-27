# Plugins

Two unrelated things share the name "plugin" in this repo. Don't conflate them.

## `plugins/` — Hyprland plugins (real, built)

`plugins/koompi-appmenu/` offers KDE's appmenu protocol so Chrome and Electron hand over
their menus, and passes each to the global menu's registrar (`RegisterSurfaceMenu`). It is
built by `./setup` into `~/.local/lib/koompi/hyprland` and by the `koompi-appmenu` package,
and loaded at the top of `execs.lua`, only when its build note matches `hl.version()`.
Hyprland 0.57.2 checks only the plugin API string, not the build, so each plugin must check
its own build (`main.cpp` here). If you're asked for compositor behavior that can't be
expressed in the `hl.*` Lua bridge (see `docs/agents/hyprland.md`), this is the precedent
to follow.

`plugins/koompi-swipe-progress/` posts how far a workspace swipe has come. It doesn't build
since Hyprland 0.57 (`managers/EventManager.hpp` is gone), and nothing loads it any more;
the package and its pacman hook are still there.

A compositor can do both without a plugin, and then neither is needed:

- It offers `org_kde_kwin_appmenu_manager` itself and tells the registrar what the plugin
  would. `tests/test_appmenu_native.sh` is the contract.
- It posts `koompiswipebegin`, `koompiswipe` (`SCREEN,DESK,X`) and `koompiswipeend` on the
  event socket, which is what the wallpaper follows (`Background.qml`), and has
  `hl.dsp.workspace.swipe_sim` to try it without a touchpad. `tests/test_swipe_native.sh`
  is the contract.

Both tests ask the compositor what it has and skip when it has nothing of the kind, like
Arch's Hyprland. With `KOOMPI_TEST_NATIVE=1` that is a failure.

## Shell-widget plugin ("clone-to-fork") — real, PoC scoped to one widget

`PluginSlot.qml` (`dots/.config/quickshell/koompi/modules/common/PluginSlot.qml`) is a
`Loader` that wraps a widget call site: it loads
`~/.config/koompi/plugins/<pluginId>/Widget.qml` when that file exists and otherwise
instantiates the shipped `builtin` component. File presence is the only signal — no
registry, no ordering, no enable state (`PluginSlot.qml:5-8`). A missing or broken
`Widget.qml` resolves to `Loader.Error` and falls back to the builtin
(`PluginSlot.qml:23-28`), so a bad fork cannot take the bar down.

Exactly one slot exists: the clock, `modules/koompi/bar/BarContent.qml:179-184`,
`pluginId: "koompi.clock"`. Every other bar widget is still instantiated inline, so
forking one of those still means editing `BarContent.qml` and losing the edit on the
next update (see `docs/agents/SKILL.md`'s ownership table).

`koompi-plugin` (`dots/.local/bin/koompi-plugin`, also `koompi plugin ...` via
`cli/src/main.zig:28`) manages the plugins directory:

- `list` — one line per plugin: id, `enabled`/`disabled`, manifest `name`.
- `clone <builtin-id>` — only `koompi.clock` (`koompi-plugin:88-97`). Copies
  `ClockWidget.qml` (the date, the time and the unread dot) to `Widget.qml`,
  from `~/.config/quickshell/koompi` or, failing that, `/etc/xdg/quickshell/koompi`,
  then writes `manifest.json`. Refuses if the id already exists enabled or disabled.
- `enable <id>` / `disable <id>` — rename `<id>` ⇄ `<id>.disabled`.
- `remove <id>` — `rm -rf` both forms.
- `validate <id>` — `manifest.json` is a JSON object, `schemaVersion` is `1`, `id`
  matches the directory, `entryPoints["bar-widget"]` names an existing file. Needs `jq`.

Layout after `koompi plugin clone koompi.clock`:

```
~/.config/koompi/plugins/
  koompi.clock/                 (or koompi.clock.disabled/ after `disable`)
    manifest.json               {"schemaVersion":1,"id":"koompi.clock","name":"Clock",
                                 "kinds":["bar-widget"],"entryPoints":{"bar-widget":"Widget.qml"}}
    Widget.qml                  your copy of ClockWidget.qml — edit this
```

`KOOMPI_PLUGINS_DIR` and `KOOMPI_SHELL_DIR` override the two directories for tests.

This is explicitly a proof of concept for one widget, not a general plugin system —
don't extrapolate a wider API surface from it.

## Not implemented

- `clone` of anything but `koompi.clock` dies (`koompi-plugin:95-97`); there is no
  second `PluginSlot` in `BarContent.qml` to fork into.
- `PluginSlot` never reads `manifest.json`: the entry point is hard-coded to
  `Widget.qml` (`PluginSlot.qml:19`). `kinds` and `entryPoints` are consumed only by
  `list` and `validate`, so today they are metadata, not a contract.
- No IPC rerouting through the slot. `PluginSlot.qml` is the 35-line `Loader` above and
  nothing else; a fork gets whatever the copied QML imports give it, unchanged
  (`koompi-plugin:110` copies the file verbatim).
- No live reload. `source` is bound to `pluginId` alone (`PluginSlot.qml:21`), so
  `clone`, `enable`, `disable`, and `remove` take effect on the next shell start —
  run `koompi reload` afterwards; `koompi-plugin` does not do it for you.
