# J. The assistant window (Super+A) is a window, not a sheet over the screen

Added 2026-12-04, after F. Base: `dev` with A, B, D, E, F, G, I. H (the right panel) is landing beside you and owns `sidebarRight/**`, `controlCenter/**` and a line in `hypr/hyprland/rules.lua`.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `tests/` or `docs/`.

## Why

The founder, 2026-12-04: "Fix Super + A that bring full screen of AI ui that isn't beautiful. Please fix it." They also asked, the same hour, that the desktop stop using wallpaper-theme patches, loud filled buttons, tooltips that cover controls and loose spacing.

What it is today (read `/home/userx/.tmp/F-handoff/shots-addendum/after-1920/founder-top-light.png` and `founder-top-dark.png`, 1920x1200):

- `intelligence/Intelligence.qml` anchors a `PanelWindow` to all four edges on the Overlay layer, and `IntelligenceContent.qml` paints one flat `colLayer0` sheet. It hides the bar, the windows and the wallpaper; a one-line question takes the whole screen.
- The rail is 190 px for five words, with the rest of its 1100 px height empty and a token meter at the bottom.
- The transcript is a 900 px column in a 1700 px field. Turns sit about 100 px apart. The user's bubble and its avatar are pinned to the far right of the column; each answer repeats a star, "KOOMPI AI · local" and a blank line.
- "Scroll to Bottom" sits on the last answer. The composer says "Message the model… "/" for commands" and shows `/` and `/clear` chips.

## Goal

Super+A opens a calm, centred window over the desktop: the bar and the wallpaper stay visible behind a dim, the window is as big as a conversation needs and no bigger, and the chat reads as a conversation rather than a log.

## The shape (the lead's decision; say in your report where you had to differ)

- **A centred card.** Width `min(screen.width - 2*gap, 1040)`, height `min(screen.height - bar - 2*gap, 820)`, centred in the area under the bar. Radius, border and shadow as the shell's other floating windows use (look at the settings window, the launcher and `StyledRectangularShadow`); the surface is the theme's (`colLayer0`/`colLayer1`), since this window does not hang off the bar. On a screen under 1100x760 it fills the area under the bar with the outer gap.
- **A scrim, not a sheet.** Outside the card: a dim that keeps the desktop readable as "behind" (reuse the token the other modal surfaces use; if none, `Appearance.colors.colScrim` at the alpha the session screen or polkit uses, and say which). A click on the scrim closes. The bar stays above or outside the scrim: decide by what looks right in the shot and say why.
- **Open and close** on one progress: the card fades and scales from 0.96 on `elementMoveEnter`/`elementMoveExit` (the roles the pane cross-fade already uses), the scrim on the same progress. Reduce Motion: fade only, 100 ms or less. Escape, Super+A and the scrim close it mid-animation without a flash. Keep the window object alive and the content built per open, as today.
- **The rail.** Icons only by default (56 px) with the name in a tooltip placed beside the icon, never over it or a neighbour; Ctrl+B still expands it. The token meter leaves the rail: it belongs to the Active Context pane (keep `ContextBudgetBar` there; nothing about tokens on the chat pane unless the context is over 80% full).
- **The header.** One row: the thread's title (or "New conversation") as the title, in `fg`; a "New chat" button; close. The word "Intelligence" goes; the window is the assistant, its title is what you are talking about.
- **The transcript.** One column, max 720 px, centred in the card. The user's turn: a bubble aligned right inside the column, no avatar. The assistant's turn: text aligned left on the column's edge, no star per message and no "KOOMPI AI · local" line; where the route matters (an escalated agent, a web search) it is F's one plain line. 16-20 px between turns of one exchange, 28 px between exchanges. F's tool lines, grounding mark and sources stay as F left them; fit them to the column.
- **The composer.** Pinned to the column's bottom, one field with send, attach and the model name (F's picker). Placeholder: "Ask anything". The `/` and `/clear` chips go from view (the commands still work when typed). "Scroll to Bottom" becomes a small round arrow button above the composer's right end, shown only when scrolled up, never over text.
- **Empty state.** A new conversation shows the field centred with three starter prompts that suit this desktop (name them in the report); no logo wall.
- **Buttons.** Neutral plates (`colLayer2` and its hover) with `fg` text. The accent is for send when there is text, and for a selected rail icon's mark. No full-accent plate elsewhere.
- **Tooltips** in this window never cover the control they describe or the one next to it.

Load the `ui-design` skill before you settle the card. **Check in once:** send the lead (SendMessage to "main") shots of the chat pane with the founder's thread and of the empty state, in dark and light, at 1920x1200 and 1366x768, before you carry the rule through the other four panes. Wait for the answer.

## Owns

- `modules/koompi/intelligence/**`
- `modules/koompi/aiChat/**` (shared with the left sidebar's chat and the island's Ask: a change there must leave those two looking as they do, or better; show both before and after)
- `hypr/hyprland/rules.lua`: at most one rule for `quickshell:intelligence`, placed after the `quickshell:.*` catch-all. H adds a `quickshell:sidebarRight` line there; add yours on its own line so the two picks do not collide.
- `tests/test_assistant_window.sh`, `tests/test_assistant_plain_lines.sh`, and `tests/test_ai_*.sh` only where an assertion reads something you moved
- new `tests/test_assistant_window_card.sh`
- `docs/manual/*` pages that describe the window

Not yours: `modules/common/**` (if a shared widget lacks a property you need, say which in the report; a new file of your own under `intelligence/` is fine), `services/**`, `modules/koompi/bar/**`, the island, the right panel, `translations/`, `docs/navigation.md` (it says the window "covers the screen": write the replacement sentences in your report).

## Acceptance

1. At 1920x1200 the card is at most 1040x820 and centred under the bar; the bar's pixels are the bar (dimmed or not, as you decided), and the wallpaper is visible around the card. At 1366x768 nothing is cut and no label is elided that fitted before.
2. A click outside the card, Escape and Super+A each close it; focus returns to the window that had it. Keyboard: the field has the keys on open; Ctrl+1..5, Ctrl+Tab and Ctrl+B work as before.
3. The chat column is at most 720 px; no per-message star or route header; turn spacing as above, measured.
4. No theme-coloured accent plate except send; no text in the accent; contrast of every text 4.5:1 or more in dark and light (measure the subtext on the card).
5. No tooltip rectangle intersects its own control or a sibling control (assert it in the test from item geometry).
6. Open and close meet the contract's Motion section, with both proofs.
7. The left sidebar's chat and the island's Ask: screenshots before and after, and their tests pass.
8. Every pane (Threads, Memory, Activity, Active Context) fits the card at both sizes with the same header and spacing rules; empty states say what the pane is for in one line.

## Tests

`tests/test_assistant_window_card.sh` (new): the card's geometry at both sizes, the scrim click, the column's width, turn spacing, the absent star/header, the tooltip rule, the motion frames. Show it failing on the base. Retarget `test_assistant_window.sh` where it assumed a full-screen sheet; keep what it proved.

## Hand-off

Report at `/home/userx/.tmp/J-handoff/J-report.md`: what changed and why, the measurements before and after, the shots (paths), every string added, shortened or orphaned, the `navigation.md` sentences, what the sidebar chat and Ask look like now, and anything you could not do. Do not run the full suite; the lead runs it on the land branch. Never skip a test inside a run you do make.
