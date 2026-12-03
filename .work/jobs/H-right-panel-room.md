# H. Right panel: room for notifications

**Parked.** Written, not dispatched. The lead dispatches it only on the founder's word.
Design: `docs/design/bar-surfaces-2026-12.md`, sections 5 and 10, item 6.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/`.
The evidence is the live screenshot the lead holds (`right-panel.png`); ask for its path and read it.

The panel's colours do not change in this job or this campaign (design, section 5).

## Goal

At 1920x1200 the right panel gives quick settings about 780 of its 1150 px. Five notifications share the last 370 and the fifth is cut. Twelve tiles are shown, six of them lit in the full accent, and two labels are cut ("Mic noise redu…", "Cleans up your voic…").
After this job the notifications get at least half the panel on that screen, and no tile label is cut.

## Owns

- `modules/koompi/controlCenter/**`
- `modules/koompi/sidebarRight/**`
- `tests/test_control_center.sh`, `tests/test_notification_center.sh`

## Steps

1. Measure first: with the default tile set and with the founder's twelve, how tall is each block at 1920x1200 and at 1366x768. Put the numbers in the report before changing anything.
2. The tile grid shows a bounded number of rows; the rest is one step away (a "More" row, or the pencil), and what the user reorders to the top is what shows. Do not remove a tile from anyone's set and do not change a default without saying which.
3. A tile's label and its second line fit: shorten the English strings that cannot (name each), and let a label that still does not fit in Khmer or German wrap to two lines before it is cut.
4. The notification list takes the room the grid gives up, and scrolls inside itself.
5. Nothing about what a tile does, the drawers, the header or the keyboard path changes.

## Acceptance

- 1920x1200 with twelve tiles: the notification list is at least half the panel's height.
- 1366x768: at least three notifications are whole.
- No label is cut in English, Khmer or German (screenshots of each).
- Every tile is reachable by pointer and by keyboard; `Down`/`Up` still walk the panel.
- A user's stored tile order is honoured; nothing in their config is rewritten.
- If anything here moves or resizes with animation, the contract's Motion section applies.

## Tests

- `tests/test_control_center.sh`, `tests/test_notification_center.sh`: the heights at the two sizes, and that every tile is still reachable. Fail on base for the half-height assertion.

## Hand-off

- The before numbers and the after numbers.
- Screenshots at both sizes, dark and light, in the three languages.
- Each string shortened, old and new.
