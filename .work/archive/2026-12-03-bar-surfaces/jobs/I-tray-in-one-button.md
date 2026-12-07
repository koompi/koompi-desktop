# I. The tray in one button, every app named

Wave 2. Depends on A (your base contains it) and G (landed: `SysTrayItem.qml` tints glyphs and keeps a plate's mark).
Design: `docs/design/bar-surfaces-2026-12.md`, section 10, item 7.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.

## Why

The founder, 2026-12-03, with a screenshot of the bar's right end (three black squares, an "A", an asterisk, a fifth square, and Easy Effects' tooltip): "these icons on the top bar are very confusing. Fix it or remove it."
Job G stops plates turning into squares, but five grey marks the size of a letter still say nothing about which app is which. Their names are the fix, and the bar is the wrong place for five names.

## Goal

The bar shows one tray button instead of a row of icons. Its list shows each app with its own icon in its own colours and its name. What the user pins from the list stays on the bar, as today.

## Owns

- `modules/koompi/bar/SysTray.qml`, `SysTrayItem.qml`, `SysTrayMenu.qml`, `SysTrayMenuEntry.qml`
- new files under `modules/koompi/bar/` for the button and its list
- `services/TrayService.qml` (shared with the waffle family: its behaviour there stays the same)
- `modules/common/Config.qml`: the `tray` block only (defaults; no new key unless you must, and say why)
- `tests/test_tray_icon_tint.sh` (only where an assertion is about the row, not the tint)
- new `tests/test_tray_one_button.sh`

Not yours: `modules/settings/BarConfig.qml` holds the founder's uncommitted work. If its Tray section needs a change, write the exact edit in your report.

## What is there

- `TrayService` splits the shown items into `pinnedItems` (on the bar) and `unpinnedItems` by `tray.pinnedItems` and `tray.invertPinnedItems` (default `true`, Settings calls it "Make icons pinned by default": every app pinned except the listed ones). `SysTrayMenu.qml` already has Pin and Unpin.
- The unpinned ones used to sit behind an overflow button. It was replaced with "shown inline on the bar" (`SysTray.qml:59-60`, "Replaces the broken expand_more overflow button"), so today both groups are on the bar.
- The waffle family has its own overflow (`modules/waffle/bar/tray/TrayOverflowMenu.qml`); read it, do not edit it.
- The founder's config: `invertPinnedItems: true`, `pinnedItems: ["Fcitx", "tray-icon tray app lab"]`, `monochromeIcons: true`, `filterPassive: true`, `ignoredItems: ["TelegramDesktop"]`.

## Steps

1. **One button.** The unpinned apps live in the button's list; the bar shows the button and the pinned apps. No unpinned app: no button. Find out why the old overflow was called broken (git history, `git log -S expand_more -- dots/.config/quickshell/koompi/modules/koompi/bar`) and say what you did about it.
2. **The default.** `tray.invertPinnedItems` becomes `false`: an app is in the list unless pinned. `tray.pinnedItems` keeps `["Fcitx"]`: the input method shows a state, not an app. Read `docs/agents/migrations.md` and the config merge (`dots/.local/share/koompi/libexec/update-lib.sh`, `tests/test_config_merge.sh`) and say exactly what an existing user gets: one who never touched the switch, and one who did. The founder's five must end up in the list with no hand edit.
3. **The button.** One glyph in the bar's scheme, sized and spaced as its neighbours. A user who has never seen it can tell what it is: the tooltip names it ("Apps in the background" or better words; say which and why), and an app asking for attention (`Status.NeedsAttention`) puts a dot on it. Load the `ui-design` skill before you choose the glyph and the list's layout.
4. **The list.** A popup under the button, cut from the bar's glass like the bar's other menus (read `GlobalMenuPopup.qml` and `SysTrayMenu.qml`; use the bar's scheme through its window, `barScheme`, and add no `Behavior` on its colours). One row per app: its icon in its own colours (no tint here: the name sits beside it), its name (`TrayService.getTooltipForItem`'s title, never the raw id unless that is all there is), and Pin. A click on a row does what a click on the icon does today (activate, or open its menu when the item only has a menu); the app's own menu is one step away on the row (right-click and a visible affordance). Keyboard: arrows move, `Enter` acts, `Esc` closes. It opens and closes on the role the bar's menus use.
5. **Pinned apps** stay on the bar as today, tinted by G's rules. Pinning from the list moves the app to the bar and unpinning moves it back, each on the bar's move role, with no jump in the row.
6. **Nothing else** about the tray changes: `filterPassive`, `ignoredItems`, the tooltip on a pinned icon, the menus, `showItemId`.

## Acceptance

- The founder's five (fixtures standing in for them, as `test_tray_icon_tint.sh` makes them) are in the list by name with their own colours; the bar shows the button and the pinned input method only.
- Every row's name is readable at 4.5:1 on the list's surface in the bar's four cases (dark and light mode, flipped and not); the list's surface follows the bar's tone like its other menus.
- A click on a row activates that app; its menu opens from the row; Pin moves it to the bar and Unpin back, and `tray.pinnedItems` holds what the user pinned.
- No unpinned app: no button. An app asking for attention: a dot on the button.
- An existing user who changed nothing gets the new default through the config merge; one who changed the switch keeps their choice. Say how you proved each.
- The waffle family's tray behaves as before (`test_waffle*` tests pass; name any you ran).
- Open and close follow the contract's Motion section; with Reduce Motion the list's fade is 100 ms or less.

## Tests

- `tests/test_tray_one_button.sh` (new): fixtures on a private bus through the real `SysTray`, as `test_tray_icon_tint.sh` does; the button with unpinned apps and none without; the list's rows, names and order; a row's click reaching the item (the fixture logs `Activate`); pin and unpin moving an app and writing `tray.pinnedItems`; the attention dot; the default with an empty config. Fails on base.
- `tests/test_config_merge.sh` or your own case: the `invertPinnedItems` default change reaches a user who kept the old default and not one who changed it.

## Hand-off

- Screenshots from `hyprshot.sh` or `shellshot.sh` of the bar's right end and the open list, dark and light, flipped and not, with a Khmer name checked for clipping.
- The glyph you chose, the tooltip's words, and why.
- What an existing user gets, both cases.
- The paragraph for `docs/navigation.md` (the bar's right end).
