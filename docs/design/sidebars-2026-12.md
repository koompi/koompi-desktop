# The sidebars, 2026-12: one of each thing

Status: built on `dev` and deployed to the founder's desktop, 2026-12-03, with the six defaults (D1 to D6) as written. Jobs and result: `.work/archive/2026-12-02-sidebars/`. Section 6 and D6 are open in `~/.config/koompi/TODO.md`.

The founder's request: "remove any redundant from the right side bar and remove the AI chat on the left sidebar and any other redundancies. Make it useful and minimal."

All paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `sdata/`, `tests/` or `docs/`.
Line numbers are at `1f060ace9`.

## 1. What was found, in short

- The right panel draws one implementation of everything already. It has been `controlCenter/Cc*.qml` plus `sidebarRight/notifications/` since 2026-10-11 (`4e2e35936`). The older quick-toggle panels, sliders and dialogs were never deleted: 38 files and 1,867 lines in `sidebarRight/` that nothing loads.
- One group of Settings switches and two config blocks still configure those dead files.
- The left sidebar holds one thing, the assistant chat (`sidebarLeft/SidebarLeftContent.qml:16-18`). With the chat gone it is empty, so it goes.
- The Intelligence window has its own, smaller chat (`intelligence/ChatPane.qml`): no slash commands, no attachments, no status line. The sidebar has the full one. So there are two chats today, and the full one is in the surface being removed.
- A few things in the panel that is drawn show the same value twice.

## 2. Inventory

### 2.1 Right panel (`Super+N`, `sidebarRightOpen`, layer `quickshell:sidebarRight`)

What is on screen, top to bottom (`sidebarRight/SidebarRightContent.qml:142-196`):

| Part | File | Notes |
| --- | --- | --- |
| Header: logo and full date; pin, Settings, Session buttons | `SidebarRightContent.qml:226-305` | |
| "Quick settings" title and the Edit pencil | `controlCenter/CcMainPage.qml:112-128` | |
| Tiles: Wi-Fi, Bluetooth, Sound, Power profile, Do Not Disturb, Keep awake, Night Light, Dark mode, then the optional modules | `CcMainPage.qml:130-262` | lists expand under Wi-Fi, Bluetooth, Sound, Power profile |
| Brightness and Volume sliders | `CcMainPage.qml:264-283` | Brightness opens the Display page |
| Battery row | `CcMainPage.qml:285-298` | opens the Battery page |
| Notifications by app, Clear all, System group | `sidebarRight/notifications/NotificationCenter.qml` | |
| Pages over the panel: Display, Battery, Edit | `SidebarRightContent.qml:180-224`, `SidebarDrawer.qml` | |

So `controlCenter/` is not a second panel. It is the head of this one; the directory kept the name of the window it used to be.

Files in `sidebarRight/` that nothing references (checked by type name and by import path across the whole shell tree):

| Files | Lines | Was |
| --- | --- | --- |
| `quickToggles/AbstractQuickPanel.qml`, `AndroidQuickPanel.qml`, `ClassicQuickPanel.qml` | 223 | the two toggle panels |
| `quickToggles/androidStyle/*` (20 files) | 715 | the Android-style toggles |
| `quickToggles/classicStyle/` `BluetoothToggle`, `CloudflareWarp`, `EasyEffectsToggle`, `GameMode`, `IdleInhibitor`, `NetworkToggle`, `NightLight` | 229 | the classic toggles |
| `QuickSliders.qml` | 147 | brightness, volume and mic sliders |
| `ChargeLimitRow.qml` | 28 | charge limit switch |
| `wifiNetworks/WifiDialog.qml`, `bluetoothDevices/BluetoothDialog.qml`, `volumeMixer/VolumeDialog.qml`, `nightLight/NightLightDialog.qml` | 394 | the four dialogs |
| `notifications/NotificationList.qml`, `NotificationStatusButton.qml` | 115 | the old flat list with its own silence and clear buttons |

Still used from that tree: `classicStyle/QuickToggleButton.qml` (the header's three buttons), `wifiNetworks/WifiNetworkItem.qml` and `bluetoothDevices/BluetoothDeviceItem.qml` (the Cc lists), `volumeMixer/VolumeDialogContent.qml` and `VolumeMixerEntry.qml` (only the widget overlay's mixer, `overlay/volumeMixer/VolumeMixer.qml:9`).

### 2.2 Left sidebar (`Super+A`, `sidebarLeftOpen`, layer `quickshell:sidebarLeft`)

- `sidebarLeft/SidebarLeft.qml` (314 lines): the window, pin (`Ctrl+P`), extend (`Ctrl+O`), detach (`Ctrl+D`, `Super+Alt+A`), IPC target `sidebarLeft`, four shortcuts.
- `sidebarLeft/SidebarLeftContent.qml` (102 lines): a tab bar that has had one tab since the translator left, and a placeholder that says "Enjoy your empty sidebar...".
- `sidebarLeft/AiChat.qml` and `sidebarLeft/aiChat/**`, plus four small helpers in `sidebarLeft/` (43 files, 7,461 lines): the chat.

Who else uses the chat files:

| User | Imports |
| --- | --- |
| `intelligence/ChatPane.qml:6-7` | `AiMessage`, `ApprovalCard` |
| `intelligence/ActivityPane.qml:5-6` | `AgentActivityPanel`, `ToolActivityRow` |
| `intelligence/MemoryPane.qml:2` | `MemoryBrowser` |
| `intelligence/ModelChip.qml:5` | `ModelPicker` |
| `intelligence/ActiveContextPane.qml:6` | `MessageSourceRow` |
| `island/pages/ask/AskView.qml:10`, `island/pages/media/LyricsAsk.qml:7` | `ThinkingIndicator` |
| `panelFamilies/KoompiFamily.qml:25-26, 44-46` | `FeedbackWindow`, `CorrectionWindow`, `MemoryBrowserWindow` |
| `services/ai/TrustLedger.qml:3`, `services/ai/HallucinationReport.qml:3` | `grounding.js` by relative path |

Used only by the sidebar's own chat: `AiChat.qml`, `ChatComposer`, `ChatTranscript`, `ChatCommands` (the slash commands), `CommandCompletion`, `composer/AttachMenu`, `ChatStatusBar`, `CommandPalette`, `KeyboardHelpSheet`, `ContextMeter`, `RecallStrip`, `testMessage.js` and the four helpers. That is 2,394 lines, and it is where `/key`, `/model`, `/attach`, `/remember` and the "nothing is listening" status line live. `docs/manual/09-the-assistant.md` documents them as the product.

Who reads the open flag: `bar/LeftSidebarButton.qml:34-52`, `screenCorners/ScreenCorners.qml:13-14`, `services/Cliphist.qml:30`, `background/Background.qml:196`, `tour/steps.js:66`, `intelligence/IntelligenceContent.qml:167`, `island/pages/ask/AskView.qml:255`, five chat files, and the waffle family (`modules/waffle/actionCenter/WaffleActionCenter.qml:17-111`, `bar/WidgetsButton.qml:17`, `bar/SystemButton.qml:12`), where the same flag opens its action center.

### 2.3 Intelligence window (`Super+Shift+I`, `intelligenceOpen`)

Five panes: Chat, Threads, Memory, Activity, Active Context (`intelligence/IntelligenceContent.qml:21-42`). Full screen, overlay layer, exclusive keyboard (`Intelligence.qml:23-42`). Its Chat pane has a plain text area and a send button (`ChatPane.qml:129-181`); its title bar has a model chip and a "Back to the sidebar" button (`IntelligenceContent.qml:157-183`).

### 2.4 Island Ask (`Super+O`)

One field and one answer on the same thread. Its last button is "Open in sidebar" (`island/pages/ask/AskView.qml:250-258`).

## 3. What duplicates what

| # | Two things, one job | Evidence | Plan |
| --- | --- | --- | --- |
| R1 | Old toggle panels, sliders, dialogs and flat notification list beside the Cc pages that replaced them | 2.1, second table | delete (S01) |
| R2 | Settings, Interface, Sidebars, "Sliders": four switches for `QuickSliders.qml`, which nothing loads | `modules/settings/interface/SidebarsSection.qml:23-64`; readers only at `sidebarRight/QuickSliders.qml:40,71,87` | delete (S01) |
| R3 | `sidebar.quickToggles` (style, columns, 18 toggles) and `sidebar.quickSliders` in the config | `modules/common/Config.qml:680-726`; readers only in `androidStyle/AndroidQuickToggleButton.qml:194-235`, `AndroidQuickPanel.qml:30,37`, `QuickSliders.qml` | delete (S01) |
| R4 | An install-time fix that appends toggles to that dead list | `sdata/install/files.sh:103-188`, called at `:277`; `tests/test_quick_toggles_migration.sh` | delete (S01) |
| R5 | The date: in the bar's clock and again in the panel's header, a few pixels below it | `bar/ClockWidget.qml:43` (`DateTime.longDate`), `SidebarRightContent.qml:241-262` (`DateTime.fullDate`) | header loses the date (S01, decision D3) |
| R6 | Wi-Fi and Bluetooth each have two switches on screen when their list is open: the tile's disc and one in the list's heading | `CcMainPage.qml:137-166` (`hasSwitch`), `CcWifiPage.qml:28-33`, `CcBluetoothPage.qml:28-33` | the list's switch goes (S01, D4) |
| R7 | Brightness slider on the panel and again on its Display page | `CcMainPage.qml:264-272`, `CcDisplayPage.qml:44-51` | the Display page's goes (S01, D4) |
| R8 | A weather widget for the bar that the bar never loads; the island's Day page shows the weather | `bar/weather/WeatherBar.qml`, `WeatherPopup.qml`, `WeatherCard.qml` (221 lines); no reference to `WeatherBar` anywhere | delete (S01) |
| R9 | Two toggle models only the dead Android toggles used | `modules/common/models/quickToggles/AudioToggle.qml`, `ScreenRecordToggle.qml` (43 lines) | delete (S01) |
| R10 | Two keys open the right panel | `hypr/hyprland/keybinds.lua:62` (`Super+N`), `hypr/hyprland/keybinds_shell_extra.lua:21` (`Super+Shift+Alt+,`, which only sets `sidebarRightOpen`, `services/Notifications.qml:337-340`) | the second goes (S01, D5) |
| L1 | Two chats on one thread: the sidebar's full one and the window's plain one | 2.2, 2.3 | the window hosts the full one; its own goes (S02) |
| L2 | Two model pickers once L1 is done: the chat's status line and the window's title-bar chip | `sidebarLeft/aiChat/composer/ChatStatusBar.qml`, `intelligence/ModelChip.qml` | the chip goes (S02) |
| L3 | Three sizes of one assistant: island field, sidebar, window; plus a detached sidebar | 2.2 to 2.4 | two sizes: the island field and the window (S02) |
| L4 | Two keys for the full assistant once the sidebar is gone (`Super+A`, `Super+Shift+I`) | `hypr/hyprland/keybinds.lua:47-52` | one key (S02, D1) |

## 4. The minimal end state

### 4.1 Right panel

One of each, and which one:

| Thing | Kept | Why this one |
| --- | --- | --- |
| Notifications | `notifications/NotificationCenter.qml` with `SystemGroup` | grouped by app, per-group clear, driven by keys; `NotificationList` is the flat one it replaced |
| Quick toggles | the `CcMainPage` tiles: Wi-Fi, Bluetooth, Sound, Power profile, Do Not Disturb, Keep awake, Night Light, Dark mode, and the modules chosen in Edit | it is what `Super+N` draws, and `tests/test_control_center.sh` drives it with real keys |
| Sliders | `CcSliderRow` for Brightness and Volume | same |
| Wi-Fi, Bluetooth | `CcWifiPage`, `CcBluetoothPage` as lists under their tiles | no second window, `Escape` folds them |
| Sound | the Sound tile (mute, output and input device) and the Volume slider (level) | the per-app mixer stays in the widget overlay (`Super+G`), its only home |
| Night light | the tile, and the Display page for Automatic, warmth and gamma | |
| Charge limit | the Battery page's row | |

Changes a user sees: the header is one row (title, Edit, pin, Settings, Session) with no date pill; the Wi-Fi and Bluetooth lists have no second switch; the Display page has no Brightness slider; Settings, Interface loses "Sliders". Everything else on screen stays as it is.

### 4.2 Assistant

- The left sidebar is gone: window, pin, extend, detach, IPC target, shortcuts, layer rule.
- The chat files move to `modules/koompi/aiChat/`. The name of the surface that used to hold them leaves the tree.
- The Intelligence window's Chat pane is the full chat (slash commands, attachments, status line, recall strip), in a column at most 920 px wide.
- The island's Ask is the small size. Its button reads "Open in window" and opens the Intelligence window on the same thread.
- The assistant can no longer sit beside a window. The island's Ask is the only size that leaves the work visible. See Risks.

### 4.3 Entry points afterwards

| Surface | Keyboard | Bar | Corner | IPC |
| --- | --- | --- | --- | --- |
| Right panel | `Super+N` | the clock, the bell, the sliders glyph; Wi-Fi, battery and the mic light open it on their own list | top-right | `sidebarRight`; `controlCenter` stays an alias |
| Assistant window | `Super+A` (D1) | the KOOMPI star at the left end (D2) | none | `intelligence` |
| Island Ask | `Super+O` | none | none | `island pageWith ask` |
| Left sidebar | gone | gone | top-left opens nothing; scrolling there still changes brightness | `sidebarLeft` gone in the koompi family |

Keys freed: `Super+Alt+A`, `Super+Shift+I`, `Super+Shift+Alt+,`.

The waffle family is not changed, with one addition: it gets an `intelligenceToggle` shortcut that toggles its action center, so `Super+A` keeps working there. N01 did the same for `Super+M`. `GlobalStates.sidebarLeftOpen` stays, because the waffle action center is built on it; no koompi-family file reads it afterwards.

### 4.4 The role model (`docs/navigation.md`)

- Roles go from six to five. "Now" was the left sidebar, named for a drawer that was never built. It is removed, not renamed.
- The Intelligence window is a utility surface, like Settings and the cheatsheet. It holds no role.
- "Decided for Phase 2, not yet built" loses the "Now" row, the "Assistant drawer" row and the sentence about `Super+Alt+A`. That plan (a 420 px drawer) is replaced by this one.
- The Edges table: the left edge opens nothing.

## 5. Removed, moved, kept

| Job | Deleted | Moved | Shrunk |
| --- | --- | --- | --- |
| S01 | 45 QML files, 2,161 lines (38 in `sidebarRight/`, 3 in `bar/weather/`, 2 toggle models, 2 dialog widgets that lose their last user); `tests/test_quick_toggles_migration.sh`, 113 lines | `QuickToggleButton.qml` up to `sidebarRight/`; `VolumeDialogContent.qml` and `VolumeMixerEntry.qml` to `overlay/volumeMixer/` | `Config.qml` by about 47, `SidebarsSection.qml` by about 42, `sdata/install/files.sh` by about 87, `SidebarRightContent.qml` by about 35 |
| S02 | 3 QML files, 515 lines (`SidebarLeft.qml`, `SidebarLeftContent.qml`, `intelligence/ModelChip.qml`) | 43 chat files to `modules/koompi/aiChat/`; `bar/LeftSidebarButton.qml` to `bar/AssistantButton.qml` | `intelligence/ChatPane.qml` from 183 to about 35, `IntelligenceContent.qml` by about 27, `keybinds.lua` by 5, `rules.lua` by 1 |

About 3,100 lines leave. The chat itself, 7,461 lines, moves and is not cut: the slash commands, the key prompt and the status line exist nowhere else.

Kept on purpose:

- `controlCenter/` keeps its directory name. Renaming 19 files and every test path buys nothing a user sees.
- The `controlCenter` IPC alias and the unbound shortcuts (`controlCenterToggle`, `sidebarRightOpen`, `sidebarRightClose`, `intelligenceOpen`, `intelligenceClose`). They are redundant, but nobody sees them and `tests/test_control_center.sh` calls the alias 17 times.
- `sidebar.keepRightSidebarLoaded` and `sidebar.cornerOpen.*`: both still do something.
- `sidebar.ai.textFadeIn`: read at `aiChat/MessageTextBlock.qml:40`. The key keeps its path; renaming it would need a migration for nothing.

## 6. Found, and not planned here

Each is a real overlap. Each needs a decision about the bar or the overlay, not about the sidebars.

| What | Evidence | Why it waits |
| --- | --- | --- |
| The clock's hover popup lists the next five to-dos; the island's Day page is the to-do list | `bar/ClockWidgetPopup.qml:12-52` | it is bar popup 3 (`Super+Ctrl+3`); removing it renumbers the popups and their tests |
| Three bar targets open the right panel: the sliders glyph, the bell, the clock | `docs/navigation.md:85` | decided on purpose in the 2026-10 campaign |
| The Sound tile and the Volume slider both show mute | `CcMainPage.qml:182-199, 274-283` | one picks the device, one sets the level; merging them redraws the grid and `test_control_center.sh` |
| `modules/common/models/AdaptedMaterialScheme.qml` is referenced by nothing | no match for the name in the tree | unrelated to the sidebars; 27 lines |

## 7. Config keys out, and migrations

| Key | Job | Stale value in a user's `config.json` |
| --- | --- | --- |
| `sidebar.quickToggles.style`, `.android.columns`, `.android.toggles` | S01 | inert |
| `sidebar.quickSliders.enable`, `.showMic`, `.showVolume`, `.showBrightness` | S01 | inert |

No migration is needed.

- The defaults merge never deletes: a key the new defaults lack is kept as the user has it (`dots/.local/share/koompi/libexec/update:242-266`, the `elif $user | has($k)` branch). The shell ignores a key it has no property for, as it has ignored `sidebar.translator` since the island campaign.
- `sdata/migrations/1791634581-control-center-modules.sh` reads `sidebar.quickToggles.android.toggles` from the user's file to seed `controlCenter.extraModules`. It reads the user's stored value, with `// []` when it is absent, so it still works for a user who has not run it, and it is a no-op on a fresh install. It stays, with its test.
- `migrate_quick_toggles` in `sdata/install/files.sh` reads the shipped list out of `Config.qml` with `sed` (`:137-141`). With the list gone it would warn "could not read the shipped quick-toggle list" on every install without the marker. So it is deleted in the same job as the key, with its test.
- `tests/test_config_merge.sh:126` checks the real defaults dump through `sidebar.quickSliders.enable`. S01 points it at a key that still exists.

S02 removes no config key.

Baseline for the deploy: `./setup update --only-files` three-way merges against the saved defaults snapshot, so the lead needs no hand-made baseline this time unless the snapshot is missing.

## 8. Translation strings

The lead adds keys and deletes orphans at merge. Workers do not edit the JSON.

New (S01): none expected. New (S02): "Open in window"; the `Super+A` bind description is not translated.

Orphaned by S01 (used only in deleted files): "%1 notifications", "Audio output", "Audio output | Right-click for volume mixer & device selector", "Bluetooth devices", "Brightness adjustment", "Connect to Wi-Fi", "Content adjustment", "Details", "EasyEffects | Right-click to configure", "Feels like %1", "Humidity", "Last refresh: %1", "Night Light | Right-click to toggle Auto mode", "Nothing", "Precipitation", "Pressure", "Refreshing (manually triggered)", "Screen record", "Sunrise", "Sunset", "UV Index", "Unmuted", "Visibility", "Wind", and the two long brightness explanations that start "<b>Dims screen content</b>" and "Adapts the <b>display (physical screen) brightness</b>". From `SidebarsSection.qml`: "Sliders", and "Microphone" if nothing else uses it.

Orphaned by S02: "Enjoy your empty sidebar...", "Open in sidebar", "Back to the sidebar", "Ask anything. Enter sends, Shift+Enter starts a line.", "Nothing asked yet", "Send (Enter)", "Stop and free the model's slot", "Stop the answer", "Switch model", "This machine answers on its own. Ask it something, or open Threads to pick up where you left off.", "cloud", "no endpoint configured", "no model".

Both lists came from a script over the tree at `1f060ace9`. The lead's orphan check at merge is the authority.

## 9. Risks

1. **No assistant beside the work.** The sidebar could be pinned next to a window, or detached. The Intelligence window covers the screen and takes the keyboard. After S02 only the island's Ask leaves the work visible, and it shows one answer, not a transcript. This follows from the request; it is listed so nobody is surprised.
2. **The full chat at 920 px.** It was laid out for a panel 40% of the screen wide. The composer's sheets (model picker, attach menu, help) open above the composer and must still read well in a wider column. S02 has screenshots for each.
3. **Focus in the window.** The window's keyboard is exclusive. The composer must have the cursor on open, `Escape` must close a sheet first and the window last, and an approval card must be answerable there. `ChatPane` drew approvals itself (`ChatPane.qml:97-107`); S02 has to show the chat's own messages draw them.
4. **The local model list.** The sidebar refreshed the on-device model list on every open (`SidebarLeft.qml:25-34`) because the local server unloads after five minutes idle. S02 moves that call to the window's open handler. Missing it makes the picker show a stale list.
5. **A 43-file move.** Every import path changes, and two services import `grounding.js` by relative path. A miss is a shell that does not load. S02's first commit is the move alone, with the shell loading and the suite run before anything else changes.
6. **Clipboard on paste.** The chat's composer reads the newest clipboard entry on `Ctrl+V`; `services/Cliphist.qml:30` keeps the list fresh only while a named surface is open. S02 swaps the left sidebar's flag for the window's and `tests/test_clipboard_watch.sh` follows.
7. **Tests that use the left sidebar as a prop.** `test_easyeffects_login.sh`, `test_grab_binding.sh`, `test_lazy_surfaces.sh`, `test_pinned_panel_focus.sh` and others open or close it only to have a panel to act on. Each must be retargeted, not weakened.
8. **`docs/navigation.md` has the founder's uncommitted desk-walk edits** in its Workspaces section, and both jobs edit other sections of it. The lead commits or sets that work aside before dispatch.
9. **Muscle memory.** `Super+Shift+I` and `Super+Shift+Alt+,` stop working. The cheatsheet is generated from the binds, so it will be right; the manual is updated in the same jobs.

## 10. Decisions for the founder

Each has a default. The job files are written to the defaults, and each step that depends on one is marked with its number so the lead can strike it.

- **D1. What `Super+A` does.** Default: it toggles the Intelligence window. `Super+Shift+I` and `Super+Alt+A` are removed, so the window has one key. Other choice: free `Super+A` and keep `Super+Shift+I`.
- **D2. The KOOMPI star at the bar's left end.** Default: it stays and opens the Intelligence window, and keeps its dot for an answer that arrived while nothing was open. It is the assistant's one pointer target. Other choice: remove the button; the bar already lays itself out without it when AI is off (`bar/BarContent.qml:163`).
- **D3. The date in the right panel's header.** Default: remove it. The bar's clock shows the date directly above, and the island's Day page has the month. The header becomes one row with the "Quick settings" title and four buttons. Other choice: keep it.
- **D4. Doubled controls inside the panel.** Default: remove the second Wi-Fi and Bluetooth switch from their lists, and the Brightness slider from the Display page. Other choice: leave them.
- **D5. `Super+Shift+Alt+,`.** Default: remove it. It opens the right panel, which `Super+N` already does. The other three toast chords stay. Other choice: keep it.
- **D6. Side-by-side assistant (Risk 1).** Default: accept the loss now. If it is missed, the answer is a later job that lets the Intelligence window dock as a column, not a second chat surface.
