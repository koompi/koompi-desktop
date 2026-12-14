# G7. The menu dropdown in the island's shape

Rules: `jobs/CONTRACT.md`. Runs beside G6: G6 touches none of the popup files or the island (checked 2026-12-14 against its branch). So G7 does not edit `tests/test_globalmenu_mac.sh` (G6's); its checks and shots go in the new `tests/test_globalmenu_shape.sh`. Heavy runs queue on `.work/tools/heavy.sh` as always.

## Why

Rithy, 2026-12-14: "for our global menu design, when hover and click on the menu the drop down should be the same design as the island invert curve and clean look. Super + M => island." His shot: Chrome's Profiles menu as a square cream panel with a thin border under a tan title pill, reading as a popup, not as the bar.

Then two close-ups, "we want to have it like this": `G7-ref/now-square-joint.png` (today: the dropdown meets the bar's underside at a hard right angle, a 1px border line down its side) and `G7-ref/want-island-joint.png` (the island: the bar's underside turns down into the side through a concave curve, the side ends in a round corner, no line anywhere, one fill). The target is the second, pixel for pixel the island's joint: same fillet radius, same far radius, no border.

## Fable's design (2026-12-14), lead-checked lines marked ✓

1. **One shape, moved.** `island/IslandShape.qml` at detach 0 is the wanted shape (square edge on the bar, concave fillet each side, round far corners, no line on the shared edge). `git mv` it to `bar/BarDropShape.qml`: island imports bar (✓ `IslandWindow.qml:7`, `IslandScheme.qml:2`), so bar importing island would cycle. Add `floatFill`, `floatBorder`, `shadow` (as `BarHungShape.qml:37-40`), defaulting to today's `colLayer0` values so the island is unchanged. `BarHungShape` stays (the screen-edge column, a different shape).
   - Three island tests find the shape by type name and must follow the rename (✓ `test_island_dictation.sh:159`, `test_island_page_switch.sh:536`, `test_island_bar_surface.sh:901,1008`); `test_island_bar_surface.sh:110` excludes `IslandShape.qml`'s `colLayer0` tokens by path, so check what token rule covers the bar folder before the defaults land there.
2. **Popup on the shape** (`bar/GlobalMenuPopup.qml`): the `background` Rectangle (radii, border, bevel, scale) becomes the shape with `fill: popup.surface` (the bar's cut, flush). Fillet `Appearance.rounding.small` (the island's), far corners `Appearance.rounding.normal`. Window width = body + 2×fillet, left margin = anchor − fillet, entries at `x: fillet`; `mask: Region { item: body }` so the fillet strips take no clicks; clamp `placedX` so both fillets land on the bar at a screen edge. Delete the 1px seam trick; no shadow; padding `Appearance.spacing.small` (check the 152px minimum).
3. **Rows like island controls:** selection from `scheme.elementActive` to `scheme.hover`, radius `Appearance.rounding.small`; text stays `scheme.fg`/`subtext`, separators `scheme.separator`. No white on light.
4. **Title:** while its menu is open the bar's tan pill goes (✓ `GlobalMenuButton.qml:46`, veil 2 when opened): the dropdown is the bar's own surface, so the bar is the neck. Keep the hover veil and bold.
5. **Submenus:** the same component at detach 1, fillet 0, `floatFill: popup.surface`, `floatBorder: scheme.separator`, no shadow, gap 5 kept. **Grow-up** (bottom bar): attached, `flipped: popup.growsUp`, as the island does.
6. **Motion:** open = the body reveals down from the bar inside a clip on `Appearance.animation.elementMoveFast`, fillets there from frame one, entries' opacity on the same reveal; replaces the 0.975 scale (✓ `GlobalMenuPopup.qml:291-303`), which would tear the seam. Wait for the first swapped frame as the island does. Close instant. Switching titles: no replay (✓ `switchTopLevel` rebuilds over two `callLater`s, `GlobalMenu.qml:144-156`): a `fresh` flag, true only when opening from closed; else the popup starts revealed. `GlobalMenu.qml` is 381 of 400 lines (✓): the flag costs 5 or fewer.

## Owns

`modules/koompi/bar/GlobalMenuPopup.qml`, `GlobalMenuEntry.qml`, `GlobalMenuButton.qml`, `GlobalMenu.qml`, new `bar/BarDropShape.qml` (moved from `island/IslandShape.qml`), `island/IslandWindow.qml` (the one use), the three island tests' type-name lines, new `tests/test_globalmenu_shape.sh`. Not `tests/test_globalmenu_mac.sh` (G6).

## Done means

- Commit 1 (move): island tests pass and island shots are pixel-identical before and after.
- Commit 2 (popup on the shape): `test_globalmenu_shape.sh` (nested) reads a per-level report and asserts window = body + 2×fillet, margin = anchor − fillet, submenu detach 1 and fillet 0, a pixel inside each fillet filled on a solid bar and the square's outer corner clear, a click on a fillet strip goes through; a menu at the right screen edge keeps both fillets on the bar.
- The joint matches the island's: a shot of the dropdown's left joint and of the island's, cropped the same, side by side in the report (as `G7-ref/want-island-joint.png`); same curve, no line.
- Commit 3 (title and motion): after Right to the next title the new popup reports reveal 1 at once; from closed it starts below 1; the open title has no pill.
- Shots (`GM_SHOTS`) in dark and light, solid and glass, top and bottom bar; a one-row menu; a submenu; hover across titles; Super+M beside an open menu. test_globalmenu_mac.sh (run, not edited), the island tests and file limits pass.
- Not in this job: one popup kept alive across title switches (the rebuild gap). If the gap shows with fillets, say so; it becomes its own job.
