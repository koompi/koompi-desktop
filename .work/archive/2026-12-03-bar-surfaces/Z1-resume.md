# Z1 resume note: the bar, Search's actions and the overview by keyboard

Paused by the coordinator on 2026-12-05 (the founder is pausing this work until next week).
Branch `z1-keyboard-bar-search-overview`, worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a3f105c0fb4c8859b`.
Everything is committed and nothing is uncommitted. There is no wip commit: every commit is a finished piece. The shapes submodule content copied into the worktree is not committed, and git does not see it.
Nothing was pushed. The live session was never touched: every run was nested (headless KWin, private bus, own HOME and runtime dir).
Paths below are under `dots/.config/quickshell/koompi/modules/koompi/` unless they start with `tests/`, `docs/` or `dots/`.

## Status of the five items

| # | Item | Status |
| --- | --- | --- |
| 1 | The bar takes the keyboard (`Super+B`) | done and tested nested (bar part passes) |
| 2 | Bar menus by keyboard | done and tested nested (bar part passes) |
| 3 | Search result actions by key | done and tested nested (search part passes) |
| 4 | Overview: arrows, Enter, Delete, Alt moves | done and tested nested (overview part passes) |
| 5 | Every other click on the bar reachable through item 1 | done. The stops are tested as a list and the clock opens the right panel by Enter. The other popups are untested one by one. |

### 1. The bar takes the keyboard

- `bar/BarKeys.qml`. `enter()` at :53 puts the keys on the first menu title, else on the window's name, else on the logo. `backTo()` is at :89. `onMenuUpChanged` at :150 and the `regrab` timer at :164 bring the keys back after Escape out of a menu: a grab taken while the menu's popup is still there left the keyboard on the app, so the grab waits 120 ms. The bar's own `HyprlandFocusGrab` is at :198. The keys are Left/Right, Tab/Shift+Tab, Home/End, Enter/Space (a click), Down (opens what hangs from the item) and Escape.
- `bar/BarKeyRing.qml` is the shared FocusRing in the bar's scheme fg. The bar uses a virtual cursor, not real focus on each button, because `click()` marks focus as Mouse and would hide the ring.
- `bar/BarContent.qml:96` has `keyStops()`, the stops in drawn order. `BarKeys` is at :124. Its signal is `gaveBack`: `left` clashes with Item's anchor-line property and the shell would not load.
- `bar/Bar.qml:275` has `toggleKeys()`, :289 the `barFocus` GlobalShortcut, and :302 the IPC `bar keys` (JSON) used by the tests. While the bar has the keys its layer is `OnDemand` and it does not auto-hide.
- `dots/.config/hypr/hyprland/keybinds_bar.lua` holds the bind, with the description "Shell: Bar - use it from the keyboard". `hyprland.lua` requires it. The bind lists in `test_manual_references`, `test_keybind_descriptions` and `test_cheatsheet_binds` include it.

### 2. Bar menus

- The app menu and the window actions read as one menubar. `bar/GlobalMenu.qml:47` is `openByKey` and :53 is `keyStops`. `bar/ActiveWindow.qml:303` is `keyStops` and :329 is `toTitles`/`toActions` (Left past the first title opens the window's actions). Escape at the top level comes back to the title. Taking an entry gives the keys back to the app. The first entry is chosen on open (`GlobalMenuPopup.chooseFirst`), and Space acts like Enter.
- A pinned tray icon's menu is an xdg popup with no keyboard, so the bar forwards keys to it: `bar/SysTray.qml:132` `handleMenuKey`, `bar/SysTrayMenu.qml:116` `handleKey`.
- Tray list: `bar/SysTrayList.qml:153`. Up/Down choose a row, Tab reaches Pin and Menu, Right opens the app's menu beside the list, Escape goes back one level.
- The update popup opens by key, `OnDemand`, with its first button focused: `bar/StyledPopup.qml:39`.
- There is no type-ahead.

### 3. Search actions

- `overview/SearchItemActions.qml` (new). `handle()` at :52: Right/Tab go on, Left/Shift+Tab go back, and past the first comes back to the row. Up, Down and Escape also go back to the row. The focused action wears the ring in the row's text colour.
- `overview/SearchItem.qml:355`: the buttons are offered while the row is the list's current item, or selected, or pointed. They are kept by their names, which fixed two bugs:
  - focus fell to the FocusScope when the model was rebuilt mid-transfer;
  - late results rebuilt the buttons under the key.
- `overview/SearchBar.qml:118`: Right at the end of the query reaches the actions. The list's `onFocusChanged` jumps the current row to 1, and the handler restores the row.
- Hover is no longer the keys' selection: a pointed row gets a lighter plate and its actions, and Enter still opens the current row.
- The hints show `→ Actions`. IPC `search keys` reports the state for the tests.

### 4. Overview

- `overview/OverviewGrid.js:60` `targets()` gives reading order. :75 `nearest()` gives direction, nearest edge first.
- `overview/OverviewWidget.qml`. `startKey` at :119 starts on the focused window. `closeSelected` (Delete) is at :148. `moveSelected` at :162 handles Alt+arrow (the desk beside it in the grid) and Alt+digit (0 means 10). `Keys.onPressed` is at :226.
- Rings: `OverviewWindow.qml`, `OverviewDeskFrame.qml`.
- Gap 14 decision: the overview has its own key handler, not a submap. None of these keys is a compositor chord (no bare Alt+arrow or Alt+digit is bound), so every global chord keeps working while it is open, and a shell crash strands no keyboard in a submap.

### 5. Other bar clicks

Stops seen nested: `logo window menu:File menu:Edit desk:1 desk:2 tray:Fcitx tray layout network clock`.
Media, timer, mode lights, updates, battery and the first-run help appear only when present.
The table of what Enter and Down do on each item is in `docs/navigation.md`, section "The bar, Search's actions and the overview by keyboard".

## Key map

| Where | Keys |
| --- | --- |
| anywhere | `Super+B`: the bar takes the keys; again, or Escape, gives them back |
| bar | Left/Right, Tab/Shift+Tab, Home/End walk; Enter/Space = click; Down = open its menu, list or card (on a desk: the overview) |
| bar menus | Up/Down choose; Enter/Space take; Right = submenu or next title; Left = out of a submenu or previous title (past the first title: the window's actions); Escape = one level back, then back to the item |
| tray list | Up/Down rows; Tab = Pin, then Menu; Right = the app's menu; Enter = the focused part; Escape = back |
| Search | Right (end of query, or on a row) = first action; Right/Tab next; Left/Shift+Tab back (past the first: the row); Enter = press |
| overview | arrows = by direction; Tab/Shift+Tab = reading order; Enter = focus or go; Delete = close; Alt+arrow = next desk; Alt+digit = that desk |

## The wtype and compositor-bind check

- wtype's virtual keyboard never fires Hyprland binds.
- Keys typed into the parent KWin through `org_kde_kwin_fake_input` reach the nested Hyprland as a real keyboard and do fire them, even under an `OnDemand` layer. `tests/kwin_fake_keys.py` does this.
- Super+B and Alt with an arrow or a digit are free in the repo config.

## Test output (real)

The new test is `tests/test_keyboard_bar_search_overview.sh`; its session is `tests/keyboard-bar-session.sh`, and `KB_PARTS` picks the parts. These are the last runs on the current code, each part run on its own through heavy.sh:

```
ok   bar: Super+B gives it the keys on the app's first menu title, ring in the bar's text colour (#e1e3e5 dark, #1b1c1d light); Left and Right walk logo window menu:File menu:Edit desk:1 desk:2 tray:Fcitx tray layout network clock; the window's menu, the app's titles, a pinned icon's menu and the tray's list open, walk and close by key; an entry taken gives the keys back; Super+B and Escape give them back
ok   search: Right and Tab reach the current result's actions, ring in the row's text colour; Enter runs the focused one; Left comes back; the pointer shows another row's action and is not the keys
ok   overview: opens on the focused window with the ring; arrows move by direction, Tab in reading order; Delete closes; Alt+Right and Alt+5 move the window to another desk; Enter focuses it
```

The bar part last passed before the final Search-only edits (`SearchItem`, `SearchItemActions`, `SearchBar`, `SearchWidget`). Those touch no bar file, but all three parts have not passed in one run on the final commit.

Static tests on the current tree:

- pass: `test_file_length`, `test_settings_knobs_read`, `test_qs_isolation`, `test_manual_references`, `test_private_bus`, `test_tour_contract`, `test_keybind_descriptions` (140 binds), `test_overview_grid`, `test_keyboard_focus_gated`.
- **fail: `test_translation_keys`**, because of the new string "Actions". `translations/` is not mine; the fix is `manage-translations.sh update`.

## Not done (next steps, in order)

1. **Failing-on-base proof.** The base tree is ready at `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/Z1/base`: `git archive` of `cd5bd399e`, plus the shapes submodule and the three new test files. Its run was cancelled while still queued. Run `bash tests/test_keyboard_bar_search_overview.sh` there through heavy.sh and keep the output.
2. **`tests/test_overview_tiling.sh`** still asserts the old arrow model: "two Rights select desk 3". The arrows now go over windows by direction, so this assertion will probably fail and needs updating to the new model. Its run was cancelled while queued.
3. **The full nested list from the brief**, still to run: `test_bar_widgets_scheme`, `test_bar_menu_glass`, `test_tray_one_button`, `test_search_blended`, `test_cheatsheet_binds`, `test_launcher_card`, plus the new test with all three parts in one run.
4. **Translations**: add "Actions" (Search's hint).
5. **Strings** for the lead:
   - "Actions" (`Translation.tr`, Search hint);
   - "Shell: Bar - use it from the keyboard" (keybind description);
   - "Gives the bar the keyboard, or gives it back" (GlobalShortcut description, not translated).
6. **Shots.** Nested crops are in `/home/userx/.tmp/Z1-handoff/shots/`:
   - bar: `bar-keys-dark/light`, `bar-actions-menu-dark`, `bar-app-menu-dark/light`, `bar-tray-menu-dark`, `bar-tray-list-dark`;
   - Search: `search-action-dark`, `search-hover-dark`, and `search-action-light` from the final run;
   - overview: `overview-selected-dark/light`.

   Check that each one exists before using it.

## Known side-effects and gaps, outside my files

- With a pinned tray icon's menu open, the bar is now in that menu's grab, so a click on the empty bar no longer closes the menu.
- The cheatsheet's "run" for `Super+B` needs `hyprland.keybinds_bar` in `services/HyprlandKeybinds.qml` `bindModules` (services is not mine).
- `hyprctl binds -j` lists Super+B twice: two `HL.Dispatcher(global)` entries, args 703 and 704, only one with a description. One press toggles once. The Super+O comparison reading was added but never inspected.
- The tests use `python3` for the fixtures and key helpers, as the repo's tests do. This differs from the global uv preference.

## Commits

```
10378b706 docs: the bar, Search's actions and the overview by keyboard
ee4ff7e7d tests: the bar, Search's actions and the overview, driven by real keys
b51974127 overview: the keys go over the windows
731dd8c78 search: Right and Tab reach a result's actions
076e3f50e keybinds: Super+B gives the bar the keyboard
3d4f7d985 bar: the keyboard walks the bar and its menus
```
