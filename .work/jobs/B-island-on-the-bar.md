# B. The island on the bar's surface

Wave 2. Depends on A: your base contains it. Read A's report (the lead gives you its path) for the real names before you start.
Design: `docs/design/bar-surfaces-2026-12.md`, sections 4 and 8 (M2, M4, M5, M6).
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.

## Goal

Attached to the bar, the island is the bar growing down: the same glass, the same text and control colours, fading with the bar. On the founder's desktop today the bar is light glass with dark text and the island under it is dark; that is the bug.
Detached it stays the theme's card, and the change between the two is a morph, not a swap.

## Owns

- `modules/koompi/island/**`
- one optional colour property each, default unchanged, in `modules/common/widgets/{StyledProgressBar,StyledTextInput,ToolbarTextField,StyledToolTip}.qml` and `modules/koompi/aiChat/ThinkingIndicator.qml`, only where the island cannot pass a colour today
- `tests/test_island_shell.sh`, `test_island_peek.sh`, `test_island_ask.sh`, `test_island_day.sh`, `test_island_media.sh`, `test_island_lyrics.sh`, only where one asserts a colour or a shape that changes
- new `tests/test_island_bar_surface.sh`

## Steps

1. **One scheme for the island.** `IslandWindow` finds its bar: `BarSurface.bars[win.screen?.name]`. Expose `island.scheme` (or the name that fits `Island.qml`): attached, the bar's `barScheme`; detached, or with no bar, a scheme that answers with the theme's tokens under the same names. Pages never ask which.
2. **Fill.** `IslandShape` takes its fill as a property. Attached with a glass bar: `scheme.glass` at `scheme.tintOver(BarTone.under(barWallpaper, top, bottom), barGlass.tint)`, where the band runs from the bar's lower edge to the island's `targetHeight` (not `bodyHeight`), as fractions of the screen's height; `GlobalMenuPopup.qml:48-57` is the pattern. Attached with a solid bar: the bar's `barSurface`. The island's own tint change (a page of another height) animates on `Appearance.animation.elementMoveFast`. The bar's own fade reaches you through `barScheme` and `barSurface`, which are already animated: add no `Behavior` on them.
3. **Colours.** Replace every `Appearance.colors.*` and `Appearance.m3colors.*` in `modules/koompi/island/**` with the scheme's token: `colOnLayer0` to `fg`, `colSubtext` to `subtext`, `colBarElementBackground` to `element`, `colBarElementBackgroundActive` to `elementActive`, `colOutlineVariant` to `separator`, `colPrimary`/`colOnPrimary`/`colPrimaryHover`/`colPrimaryActive` to the accent family, `colError`/`m3error`/`m3onError` to the error pair, `colTertiary` to `accent`. The detached card's own `colLayer0` and `colLayer0Border` stay.
4. **Nothing unset.** `StyledText` defaults to `m3onBackground` and `MaterialSymbol` to a theme colour. Every one in the island (63 and 15 at base) sets its colour from the scheme. The shared widgets the island uses (`StyledProgressBar`, `StyledTextInput`, `ToolbarTextField`, `StyledToolTip`, `ThinkingIndicator`, `RippleButton`, `StyledListView`'s scroll bar) get a scheme colour passed in; where one has no property for it, add an optional one whose default is today's value.
5. **The error peek** (`peek/PeekRow.qml:19-31`) keeps a red plate: the scheme's `error` and `onError`.
6. **Morph.** One shape draws attached and detached. Drive it from one animated value (0 attached, 1 detached) on the role the island's own reveal uses: the fillet goes to zero, the top corners to the card's radius, the offset to the gap, the fill from the bar's surface to `colLayer0`, the border and the shadow fade in. The two-item swap by `visible` in `IslandShape.qml` goes. During the morph the fill's alpha stays at or above 0.2.
7. **Ask's route label** (`pages/ask/AskView.qml:157` and `:235`): when the text changes (another model, or Automatic changing route in job E), the old text fades out and the new fades in on `elementMoveFast`. Do not change what the label says.
8. Do not change `IslandWindow`'s attach condition, the layer, the namespace, focus handling or any page's layout.

## Acceptance

- Attached over a glass bar, flipped or not: the island's fill at the bar's lower edge matches the bar's within what the raised tint explains; if a step shows at the seam, say how large and what you did about it.
- Every page (Now Playing with and without lyrics, Day, Timer with pomodoro and stopwatch, Ask, Translate, the language picker), the page dots and a peek (plain, with a bar, error) are readable in four cases: dark mode over a bright wallpaper (flipped), dark over dark, light over dark (flipped), light over bright. Readable means 4.5:1 for text against the fill, measured on the screenshot for the faintest text of each page.
- With a window under the island, the window does not show through sharp or blurred.
- `grep -rnE "Appearance\.(colors|m3colors)\." modules/koompi/island` shows only the detached card's two tokens.
- A page switch that changes the island's height does not change its colour during the resize.
- The bar going glass to solid with the island open: island and bar change over the same frames.
- Fullscreen on and off with the island open: it morphs; no frame shows both shapes or neither.
- Reduce Motion: colours 100 ms or less, the morph none.
- Detached (a floating bar, `cornerStyle` 1) at rest it is pixel-for-pixel today's card.
- A bottom bar: the island is flipped and still matches.
- Ask's label fades when the model changes; with Reduce Motion it takes 100 ms or less.

## Tests

- `tests/test_island_bar_surface.sh` (new). Static: no theme colour token in the island but the card's two; every `StyledText` and `MaterialSymbol` under `modules/koompi/island` has a `color:` (the scan proves itself on a fixture first). Runtime: the real `IslandWindow` with a stand-in bar registered in `BarSurface` whose scheme is flipped: the fill and one text colour follow it; flip it and sample every frame: one shared progress with the bar's, landing within 200 ms, the alpha floor, both Reduce Motion cases; change `attached` and sample the morph value the same way. Fails on base.
- The existing island tests keep every assertion that is not about a colour you changed.

## Hand-off

- Screenshots from `hyprshot.sh`: each page and each peek in the four cases; the island over a window; the seam, cropped and enlarged. Say what you saw in each.
- Frame sequences: bar glass to solid with the island open; fullscreen on and off; a page switch.
- The contrast numbers for the faintest text per page.
- Each shared widget you added a property to, and its default.
- The paragraph for `docs/navigation.md` (the island's section).
