# N07 report: Ask and Translate in the island

This is a claim, not a verification. Every output quoted below is real; nothing was deployed, pushed or run against the live session.

## Branch and commits

- Worktree: `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-ac5ee0e758f3ab8df`
- Branch: `worktree-agent-ac5ee0e758f3ab8df`
- Base: `dev` at `f47461387`
- Commits, oldest first:

| Commit | Message | What it does |
| --- | --- | --- |
| `4e9fd1aa9` | sidebar: the translator tab goes, with its switch and config keys | removes the tab, its switch and `sidebar.translator` |
| `ff87b9a68` | island: the Ask page, with Translate as the field's other face | adds the page, the bind and `tests/test_island_ask.sh` |
| `dde74eb1a` | tests: with nothing playing, the island opens on Ask | the 3 strings in `test_island_shell.sh` you allowed; drop it at merge in favour of N04's "day" |
| `ef4d4f0f5` | docs: translation is the island's Ask field, Tab | navigation.md and manual chapter 9 |
| `92195a328` | tour: the left-panel step points at Super+O for a quick question | one line in `tour/steps.js` |
| `cad97feb5` | island: the question and answer line up with the field icon and the footer | the screenshots showed the answer column 5 px left of the field icon and footer; `x` and `width` on one Column in AskView |

HEAD is `cad97feb5`. The worktree is clean. Every message ends with the Claude-Session trailer.

## Files

QML paths are under `dots/.config/quickshell/koompi/modules/`.

**Added**

| File | Lines | What it is |
| --- | --- | --- |
| `dots/.config/hypr/hyprland/keybinds_island.lua` | 5 | `hl.bind("SUPER + O", hl.dsp.global("quickshell:islandAsk"), { description = "Shell: Island - ask" })` |
| `koompi/island/pages/AskPage.qml` | 68 | the page N01's registry already names as `ask`; holds the two faces; Tab/Backtab swap them; `pageWith ask translate` opens on Translate |
| `koompi/island/pages/ask/AskView.qml` | 260 | the one-line field and the answer; capped at 420 px, then it scrolls |
| `koompi/island/pages/ask/TranslateView.qml` | 323 | the two panes, side by side or stacked when the island is narrower than 720 |
| `koompi/island/pages/ask/LanguagePicker.qml` | 144 | language list with a filter field |
| `koompi/island/pages/ask/TranslateRunner.qml` | 72 | one `trans` process per Enter; a new Enter stops the old one |
| `koompi/island/pages/ask/AskButton.qml` | 53 | small RippleButton |
| `koompi/island/pages/ask/ask.js` | 91 | pure helpers: visible text, exchange slicing, provider name, `trans -list-all` parsing, argv |
| `tests/test_island_ask.sh` | 289 | the new test |

**Modified**

- `dots/.config/hypr/hyprland.lua`: `require("hyprland.keybinds_island")` on line 24, after `keybinds_shell_extra`.
- `common/Config.qml`: the `sidebar.translator` block is removed (−4). The file is 822 lines against its 827 allow row; the allow file was not touched. `language.translator` stays, because Search's translate row and the island use it.
- `koompi/bar/LeftSidebarButton.qml`: `visible: aiChatEnabled`; the `translatorEnabled` property is gone.
- `koompi/sidebarLeft/SidebarLeftContent.qml`: the tab entry and component are gone; the tab bar shows only when there is more than one tab.
- `settings/interface/SidebarsSection.qml`: the "Enable translator" switch is gone.
- `koompi/tour/steps.js`: line 64, shown below.
- `docs/navigation.md`: lines 33, 42 and 74, plus new line 203, shown below.
- `docs/manual/09-the-assistant.md`: the translator paragraph (2 lines) becomes 5 lines on the island.
- `tests/test_island_shell.sh`: lines 85, 86 and 96, "media" → "ask", as you allowed. Nothing else in that file changed.

**Deleted**

- `koompi/sidebarLeft/Translator.qml` (251 lines)
- `koompi/sidebarLeft/translator/LanguageSelectorButton.qml` (41 lines)
- `koompi/sidebarLeft/translator/TextCanvas.qml` (86 lines)

The `translator/` directory is gone with them.

## New `Translation.tr` strings (14), no JSON edited

"Ask anything", "Could not translate. Check the connection.", "Detect language", "New chat", "No model is set up", "On this computer", "Online: %1", "Open Settings", "Open in sidebar", "Search languages", "Swap languages", "Text to translate", "The assistant wants to do something that needs your approval", "Translation".

These strings already have keys and are reused: "Translate", "Ask", "Copy", "%1 characters", "Translating...", "%1 needs an API key", "Sign in to ChatGPT to use %1".

`test_translation_keys.sh` fails until the keys are added. That is expected; its output is under "Static checks".

## Acceptance

All heavy runs went through `.work/tools/heavy.sh`. Logs are in `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N07/accept/` and `.../N07/static/`.

### `tests/test_island_ask.sh`

The test runs in nested Hyprland with a private bus and its own HOME and XDG. The model is a loopback fixture and `trans` is a PATH shim, so nothing reaches the network.

Command: `.work/tools/heavy.sh bash tests/test_island_ask.sh`, exit 0. Output with the qs log lines filtered out:

```
ok   static: no translator tab, block or switch; SUPER + O bound once, in keybinds_island.lua; keybinds.lua not grown
ok   setup: the fixture model is the assistant's model
ok   Hyprland registers Super+O as "Shell: Island - ask"
ok   Super+O's dispatcher opens Ask with the field focused
ok   hi and Enter: the answer shows under the question
ok   hi and Enter: exactly one request reached the model
ok   the footer names the model and where it runs
ok   a second question is in flight
ok   Escape during an answer cancels it and the island stays
ok   a second Escape closes the island
ok   island page ask: the field has focus
ok   Tab turns the field into Translate, which says it is online before anything is sent
ok   typing sends nothing to trans
ok   Enter runs trans once and shows the result
ok   trans gets the text and the configured engine and languages
ok   a second Enter while one runs leaves one process
ok   a failing trans says so and keeps the source text
ok   Tab again returns to Ask
ok   policies.ai 0: island page ask leaves the island shut
ok   island Ask and Translate: one request per Enter, cancel then close, one trans per request, online said first, off with policies.ai 0
```

### Other heavy runs, each through heavy.sh, all exit 0

| Test | Output tail |
| --- | --- |
| `test_island_shell.sh` | `ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists` |
| `test_ai_e2e.sh` | `test_ai_e2e: all assertions passed` |
| `test_ai_remote_default.sh` | `ok   key gate: no key -> advice, user turn kept, no curl (send and compaction); ...` |
| `test_keyboard_focus_gated.sh` | `ok   focus: every layer surface asks for the keyboard only while its flag is open (10 on-demand windows named)` |
| `test_lazy_surfaces.sh` | `ok   lazy surfaces: not built while closed, built on open, kept warm or dropped, a drawer on a closed sidebar` |
| `test_motion.sh` | `ok   probe: every role inside the budget, Reduce Motion collapses spatial roles, ...` |
| `test_bar_wiring.sh` | `ok   headless: modes, update glyph, Control Center glyph, bell, clock in order; clicks wired; dot on the bell, no count; battery percent` |
| `test_bar_keys.sh` | `ok   headless: 12 forced updates, badge beside the status cluster, popups inside the screen, clock popup over IPC, updates popup over clicks` |
| `test_search_ranking.sh` | `ok   ranking: sections in order under headings, a Top Hit across providers, ...` |

### Static checks

| Test | Exit | Output tail |
| --- | --- | --- |
| `test_file_length.sh` | 0 | `ok: 1076 files under cap, 29 allow-listed and not grown` |
| `test_keybind_descriptions.sh` | 0 | `keybind descriptions: all 148 binds described or hidden` |
| `test_cheatsheet_binds.sh` | 0 | `ok   cheatsheet-binds: 11 categories, 178 described binds, all checks pass` |
| `test_manual_references.sh` | 0 | `PASS every chapter is 150 lines or fewer` |
| `test_tour_contract.sh` | 0 | `ok` |
| `test_tour_tiling_keys.sh` | 0 | `ok   tour keys: every shown chord is bound, tiling moves taught by keyboard` |
| `test_toggle_cli.sh` | 0 | `toggle cli: all checks passed` |
| `test_translation_keys.sh` | 1 | `FAIL: 14 Translation.tr literal(s) have no key in en_US.json:`, followed by the 14 strings above. Expected. |

### Greps

From the worktree root:

```
$ grep -rn 'sidebar.translator\|sidebarLeft.translator\|translatorEnabled' dots tests docs | grep -v docs/design/
(no output)
```

Without the filter, the only hits are `docs/design/island-2026-11.md` lines 232, 313 and 315. That is the design note, so I left them.

```
$ wc -l dots/.config/quickshell/koompi/modules/common/Config.qml
822
```

The allow row is 827. `tests/file-length-allow.txt` is untouched, as the job says.

### Stale `sidebar.translator` in an existing user's config.json

I read the `koompi` skill and `docs/agents/migrations.md`. A migration is only for:

- state outside the synced trees;
- renames;
- in-place rewrites.

`config.json` defaults are merged three-way by `merge3` in `dots/.local/share/koompi/libexec/update` (lines 242–266), which keeps keys the user has that the defaults never had.

I ran an offscreen probe with the staged root that `cmd_dump_defaults` builds. The seeded file was `{"policies":{"ai":2},"sidebar":{"keepRightSidebarLoaded":false,"translator":{"enable":true,"delay":300}}}`:

```
DEBUG qml: PROBE ready=true keep=false translator=undefined
--- config.json sidebar after one write
sidebar.translator: gone
sidebar.keepRightSidebarLoaded: True
policies.ai: 2
top-level groups: 47
```

The log had no WARN or ERROR lines. The shell's JsonAdapter writes back only keys it knows, so the old key drops out on the first write, user values stay, and nothing warns. No migration was written. This matches `docs/design/island-2026-11.md:315`, "No migration is expected".

`keep=false` before the write and `True` after are both the probe's own doing: it flips that key to force a write.

## Fail-first proof (no stash)

I made a throwaway detached worktree at `f47461387` and copied in only `tests/test_island_ask.sh`, then ran it through heavy.sh. Exit 1. Quoted lines:

```
FAIL: sidebarLeft/Translator.qml still exists
FAIL: the sidebar's translator/ directory still exists
FAIL: the sidebar's translator is still named: .../bar/LeftSidebarButton.qml:19:    property bool translatorEnabled: Config.options.sidebar.translator.enable
FAIL: Config.qml has a translator block besides language.translator
FAIL: Settings still offers 'Enable translator'
FAIL: SUPER + O is not bound once to quickshell:islandAsk with its description: ''
FAIL: SUPER + O is not in keybinds_island.lua
FAIL: hyprland.lua does not require hyprland.keybinds_island
FAIL: Hyprland registers Super+O as "Shell: Island - ask": got 'missing', wanted 'registered'
FAIL: Super+O's dispatcher opens Ask with the field focused: got 'rest none', wanted 'open ask askField'
FAIL: hi and Enter: exactly one request reached the model: got '0', wanted '1'
FAIL: Tab turns the field into Translate, which says it is online before anything is sent: got 'none missing', wanted 'translateSource Online: Google'
FAIL: Enter runs trans once and shows the result: got '0 missing', wanted '1 CANNED-TRANSLATION'
FAIL: trans gets the text and the configured engine and languages: got '', wanted '-brief -no-bidi -engine google -source en -target km -- hello'
FAIL: a failing trans says so and keeps the source text: got 'missing | missing', wanted 'Could not translate. Check the connection. | hello'
```

Three checks pass on the base too: "setup", "a second Escape closes the island" and "policies.ai 0: island page ask leaves the island shut". They are guards, not the change itself. The base has no Ask page, so "ask" never opens.

The throwaway worktree was removed with `git worktree remove --force <exact path>`.

## Full suite

Command, from the worktree root at `92195a328`:

```
.work/tools/heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh
```

It exited 1. The tail:

```
231 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh test_translation_keys.sh
```

The lead's baseline on `6e2a427cd` was 229 passed, 2 skipped, 3 failed, out of 234 tests. This run has 236:

- `f47461387` has 235 `tests/test_*.sh`, one more than the baseline commit;
- `tests/test_island_ask.sh` adds one more.

Compared with the baseline:

| Test | Baseline | This run | Note |
| --- | --- | --- | --- |
| `test_audiod_no_socket.sh` | failed | failed | the same `build.zig:11` `.ReleaseSafe` error, "FAIL: audiod does not build" |
| `test_shell_services.sh` | failed | failed | Same cause: cargo test 302 passed, 0 failed; clippy clean; shelld conformance passed; only the zig audiod build fails. |
| `test_overview_tiling.sh` | failed (flake) | passed | |
| `test_translation_keys.sh` | passed | failed | expected: "FAIL: 14 Translation.tr literal(s) have no key in en_US.json", the 14 strings above |
| `test_island_ask.sh` | — | `ok` | new |
| `test_island_shell.sh` | passed | `ok` | |

The full log is `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N07/suite.log`.

**After the suite, at `cad97feb5`.** The one later commit changes two lines in `AskView.qml`. I reran what it can touch, in one heavy.sh hold (`N07/after.sh`):

```
HEAD cad97feb5
test_island_ask exit 0
test_file_length exit 0
shots exit 0
```

`test_island_ask.sh` printed the same 20 `ok` lines as above, and `test_file_length.sh` printed `ok: 1076 files under cap, 29 allow-listed and not grown`. The full suite was not rerun for this commit.

## Screenshots

All shots are in `/home/userx/.tmp/N07-handoff/shots/`, taken at `cad97feb5`. Sizes come from `magick identify`:

- the 14 nested-Hyprland shots are **1920x1200**;
- `translate-1366.png` is **1366x768** (headless KWin).

The raw run directories are still there with their logs (`run.log`, `ipc.log`, `qs.qslog`, `hyprland.log`): `/tmp/N07-hypr`, `/tmp/N07-shell` and `/tmp/N07-nomodel`. Delete those three exact paths when you are done with them. The script is `N07/shots.sh`. The model is the loopback fixture and `trans` is the PATH shim. Dark comes first; for light, `palette-light.json` is copied into the generated colours and qs is restarted. I looked at every shot in full, and at an island crop of each in dark and light.

**Ask**

| Shot | What it shows |
| --- | --- |
| `ask-no-model-{dark,light}` | "No model is set up" in the field's place, a filled "Open Settings" button and "Translate". There is no chip and no footer. |
| `ask-empty-{dark,light}` | The chat icon and the caret in "Ask anything". On the right, the where chip (computer icon, "On this computer"), then "Translate". Page dots below; the island is 600 wide. |
| `ask-answer-{dark,light}` | The question in subtext; the three-paragraph answer; the footer "Fixture (Llm) · On this computer", then Copy, "New chat" and "Open in sidebar". The chip is gone from the field row once asked. The question, answer and footer text line up with the field icon at x=185 in the crop. |
| `ask-long-{dark,light}` | The question is Khmer (តើខ្ញុំអាចការពារកុំព្យូទ័ររបស់ខ្ញុំយ៉ាងដូចម្តេច?). It renders without clipping, the subscripts are intact, and it sits on one line. The answer is a 12-item markdown list with bold lead-ins. The island stops growing at item 7 (the page cap is 420) and the rest scrolls. The footer stays visible under the cut. |

**Translate**

| Shot | What it shows |
| --- | --- |
| `translate-{dark,light}` | Two panes side by side at 720. The top row reads "Detect language ▾", a dim swap arrow (there is no source to swap from), "Khmer ▾" and "Ask". The source pane holds an English sentence and "80 characters". The result is the Khmer shim output in two lines with no clipping, then Copy. The footer has "Online: Google" with the cloud icon and a filled "Translate". |
| `translate-khmer-{dark,light}` | Source "Khmer ▾", target "English ▾", and the swap arrow is now active. The source is 149 Khmer characters wrapped on 3 lines inside its pane, with stacked consonants intact and no clipping at the pane edge or the divider. The English result is 4 lines. The shim log shows `-source km -target en`. |
| `translate-1366` (KWin, 1366x768) | `island pageWith ask translate` opened Translate on its first call, empty: the placeholders "Text to translate" and "Translation", "0 characters", and Copy and Translate disabled. Typing with wtype did not reach the field under KWin, so this shot shows the layout and fit, not a result. |

**Other**

| Shot | What it shows |
| --- | --- |
| `sidebar-left-{dark,light}` | The left sidebar with only the assistant, and no tab bar now that one tab is left. The thread holds the two island questions, which shows that "Open in sidebar" continues the same thread. |
| `cold-open-first-call.png` and `cold-open-second-call.png` | Evidence for the finding below: the same `island page ask` call, first and second time. |

**Paragraph spacing.** The first answer shows gaps between paragraphs; later answers and the sidebar do not. Qt's markdown import takes the paragraph margin from the document's font. A fresh Text gets a point-size font and so a margin; after a font with a pixel size is applied, it gets none. The fixture sends each answer in one chunk, so only the very first render looks spaced. A real streamed answer re-imports on every chunk and ends up like the sidebar. I left this alone.

**Finding: the first open from a cold start does nothing (Hyprland, full shell).** This is not in N07's files, and it is the reason the first no-model shot was blank. `N07/nomodel.sh` ran the full shell in nested Hyprland and read the island's props after each `island page ask`:

```
== start
rest

false
== a fresh, nothing seeded
rest

true
== b second open, nothing seeded
open
ask
true
== d model emptied
open
ask
true
```

The lines are state, current page and built. On the first call the window gets built but the island stays at rest. Every later call opens, including with no model and right after a `config.json` rewrite.

The same first call under KWin (`translate-1366`) opened. So did the first Super+O in `test_island_ask.sh`, which runs `Island` alone in a probe shell.

My guess, not verified: `IslandWindow` adds itself to `GlobalFocusGrab` before its fresh surface is mapped, Hyprland clears the grab, and `onDismissed` closes the held island.

What a user would see: the first `Super+O` after the shell starts does nothing unless something has already built the island window, such as a peek or a hover. It lives in `Island.qml`/`IslandWindow.qml` (N01/N03), so I did not touch it. `shots.sh` makes one throwaway open first, with a comment saying why.

## Exact lines changed in shared files

**`dots/.config/quickshell/koompi/modules/koompi/tour/steps.js`**: line 64 only, the `body` of the left-panel step. Its keys stay `["Super","A"]`.

- was: `body: "The panel on the other side. Today it holds the assistant and the translator.",`
- now: `body: "The panel on the other side. Today it holds the assistant.\n\nFor a quick question, press Super and O: a one-line field opens under the bar. Tab there turns it into a translator.",`

**`docs/navigation.md`**: four lines.

- **Line 33**, Search, the `translate <text>` sentence.
  - was: "runs the left sidebar's `trans -brief` call with ..."
  - now: "runs `trans -brief` with the engine and languages from `language.translator`, the call the island's Translate makes; ..."
- **Line 42**, the "Now" role paragraph.
  - was: "It still holds the inherited AI and translator tabs, and those are ..."
  - now: "It holds only the inherited assistant tab, which is the thing being replaced rather than the thing being specified; translation moved to the island's Ask page, `Tab` in its field."
- **Line 74**, the Left sidebar row of the entry table, the visibility cell.
  - was: "one button, hidden unless AI or translator is enabled"
  - now: "one button, hidden when `policies.ai` is 0"
- **Line 203**, new, in "Shell surfaces", after the `Super+M` row: "| `Super+O` | the island's Ask page, cursor in the field; `Tab` turns it into Translate and back |"

No other line in either file changed.

## Deviations

- **The test runs the bind's dispatcher, not a key press.** A key typed with wtype into nested Hyprland never reaches a compositor bind, which I checked by trying it. So the test does two things:
  - reads the bind from `hyprctl binds -j`: SUPER is modmask 64, key `o`, description "Shell: Island - ask";
  - runs `hyprctl dispatch 'hl.dsp.global("quickshell:islandAsk")'`, the expression the static check pins, the way the cheatsheet runs a row.

  Typing into the focused field does work, so everything after the open uses real keys.
- **The model chip is shown in the empty field row before sending.** It reads "On this computer" or the provider's name, so the user sees where the text goes before pressing Enter. After an answer, the same fact moves to the footer as "Model · where".
- **Translate obeys `policies.ai` 0.** It is the same page as Ask, so `policies.ai` 0 hides both, and nothing translates from the island. Search's `translate <text>` row is unaffected.
- **The `test_island_shell.sh` label is not updated.** The label on line 85 still says "the media page". You allowed the three expectation strings only.
- **The manual does not name `Super+O`.** `tests/test_manual_references.sh` checks every backticked chord in `docs/manual/` against its BIND_MODULES list, and that list lacks `keybinds_island.lua` (open question 1). The chapter therefore says to open the island with `Super+M` and go to the Ask page. Once the list has the module, the chapter can say `Super+O`.

## Open questions

1. **The cheatsheet will not list Super+O.** `services/HyprlandKeybinds.qml` line 29 replays a fixed `bindModules` list, and `hyprland.keybinds_island` is not in it. The bind works without it; it just does not appear in the cheatsheet. `tests/test_manual_references.sh` (BIND_MODULES, lines 22–24) and `tests/test_cheatsheet_binds.sh` (line 33) have the same gap. None of these three files is in N07's list, so I left them. Each needs one name added; `test_window_groups.sh` line 18 shows the pattern of checking the replay.
2. **A stale comment outside my file list.** The header comment of `services/launcherSearch/Translator.qml`, line 9, still says Search makes "the same `trans -brief` call the left sidebar's ..." translator does.
3. **The sidebar button's ping dot shows after island answers.** The Ask page writes into the assistant's current thread on purpose ("Open in sidebar" continues it), so the KOOMPI button shows its unread dot after an island answer. Keep it or suppress it?
4. **The 14 strings above need keys** before `test_translation_keys.sh` passes.
5. **The first open from a cold start does nothing in Hyprland**, as described under Screenshots. Someone owning `Island.qml`/`IslandWindow.qml` should look at it, and it will hit `Super+O`'s first press after login. `test_island_ask.sh` does not catch it, because it runs `Island` in a probe shell where the first open works. A full-shell check of "first `island page ask` after start reads open" would catch it.
