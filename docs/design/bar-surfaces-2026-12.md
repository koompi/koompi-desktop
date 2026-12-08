# Bar surfaces: the island, the dictation pill and Ask follow the bar

Status: building, 2026-12-04. Landed on `dev`: G, A, D, E, I, B, F (`dd7c8b72f`). H building; C waits on the founder's Kiri commit. Not deployed.
Jobs and their reports are in `.work/` while the campaign runs; the job table is in section 9.

The founder asked for four things on 2026-12-03:

1. "For the island background colors make it inherit with the top bar background colors."
2. "Check the right sidebar and Kiri STT as well."
3. "For the Ask I would like to update the provider when online to use ChatGPT as the provider, authentication subscription."
4. "See how we can improve our UI", and later: "make sure the animation must be smooth when switching".

And, after wave 1 was built:

5. "A small button with the bottom half of the KOOMPI logo that indicates the dropdown island, so users can click or use the shortcut."
6. "Make the right sidebar UI design, especially [its] clean background, like the island. Compare the two." Asked how, the founder picked "follow the bar".
7. Of the tray icons: "these icons on the top bar are very confusing. Fix it or remove it."

QML paths are relative to `dots/.config/quickshell/koompi/` unless they start with `dots/`, `docs/`, `tests/` or `~`.

## 1. Decision in short

- **One rule.** A surface that touches the bar is cut from the bar. A surface that floats clear of it keeps the theme.
  - Touching: the attached island (open and peek), the bar's menus (already done), Kiri's dictation pill.
  - Floating: notification popups, the detached island card, the Intelligence window.
  - The right panel floats but follows the bar too, by the founder's choice (section 5).
- The bar's colour set gains an accent and an error pair, fades as one when the bar changes, and is published per screen so other windows can read it.
- The island fills with the bar's glass and paints with the bar's colours. Detached it stays a theme card and morphs between the two.
- At rest, the attached island is a small tab hanging from the bar's lower edge at the centre, with a down chevron in it. A click opens the island as `Super+M` does (section 4).
- The right panel takes the bar's surface and colours like the island: one flat fill, neutral text, the accent only where something is on, and room for notifications (job H, after B).
- The tray becomes one button whose list names each app in its own colours; pinned apps stay on the bar (job I).
- Kiri's pill takes the bar's surface from a small runtime file. Solid in the bar's tone first; glass is a second step, verified on its own. Blocked until the founder commits their Kiri work.
- The assistant gets one new model choice, **Automatic**, for Ask and the Intelligence window alike: the founder's picked ChatGPT plan model when online and signed in, otherwise the model on this computer, and it says why when it fell back.
- No ChatGPT model is hard-coded. After sign-in the plan's models are listed and the founder picks.
- Three fixes the screenshots asked for: tray icons that are black squares, the assistant window showing its plumbing and the model's name three times, a low-battery notice that outlives the low battery.

## 2. What is there today (verified at `a47974515`)

- **The bar's surface** is not one colour (`modules/koompi/bar/BarContent.qml:68-87`): transparent with `bar.showBackground` off; glass (`scheme.glass` at `glassChoice.tint`) with `bar.smartTransparency` on, no window touching the bar and the wallpaper measured (`services/BarTone.qml`); otherwise solid `colBarBackground`. `glassChoice.flipped` turns the tone: dark text on light glass in dark mode.
- **The bar's colours** are `modules/koompi/bar/BarScheme.qml`: ten neutrals (`fg`, `subtext`, `inactive`, `element`, `elementActive`, `hover`, `pressed`, `group`, `separator`, `worstCase`). No accent, no error.
- **Who can read them.** `Bar.qml:70-76` puts `barScheme`, `barGlass`, `barSurface`, `barWallpaper` on the bar window. Every reader is a child of that window (`QsWindow.window`). No other window can find them.
- **Fading.** Only the bar's background rectangle fades (`BarContent.qml:106`). `Behavior on color` exists in six bar files; most bar text jumps when the tone flips. On the founder's desktop that is every time a window touches the bar, because the glass there is flipped and the solid bar is not.
- **The island** fills, attached, with static `colBarBackground` (`island/IslandShape.qml:42`) and, detached, with a `colLayer0` card drawn by a second item; the two swap by `visible`, no morph. It attaches when the bar is open on that screen, horizontal, not floating, not autohiding, drawn with a background, and nothing is fullscreen (`IslandWindow.qml:29-30`). 37 of its files name theme colours, but only about ten tokens, and 42 of roughly 180 uses are already bar tokens.
- **Blur.** `dots/.config/hypr/hyprland/rules.lua:133` sets `xray` on every layer. `quickshell:.*` is blurred with `ignore_alpha 0.79` (181-182); the bar and `quickshell:barMenu` use `0.2` (186, 191). Glass tint starts at `0.3` (`BarContent.glassFloor`). The island (`quickshell:island`) is blurred today only because `colBarBackground` is 0.85/0.90 alpha.
- **Kiri** (`~/workspace/kiri`, Rust, GTK4) draws its pill as an Overlay layer from the top edge over the bar's centre (`src/ui/voice.rs`), coloured from matugen's `colors.json` (`src/ui/theme.rs`), with no layer namespace, so no blur rule matches it. The founder's uncommitted change makes it opaque because see-through let the bar's icons ghost.
- **Ask** has no model of its own (`island/pages/ask/AskView.qml:22`): it uses `Ai.getModel()`. `docs/navigation.md` calls Ask and the window "two sizes on one thread".
- **ChatGPT plan sign-in** is built and never run with a real account: `scripts/ai/chatgpt_auth.py` (`login`, `token`, `status`, `logout`), `services/ChatGptAccount.qml`, `modules/settings/ai/ChatGptProvider.qml`, `services/ai/ResponsesApiStrategy.qml`, `services/ai/request-errors.js`. A plan model must be typed by id in Settings; none is configured; after a sign-in nothing changes for the user.

## 3. The bar's surface, shared (job A)

### 3.1 Tokens

`BarScheme` gains `accent`, `onAccent`, `accentHover`, `accentActive`, `error`, `onError`.
Unflipped they are the theme's (`colPrimary`, `colOnPrimary`, `colPrimaryHover`, `colPrimaryActive`, `m3error`, `m3onError`).
Flipped, `accent` is the theme's primary mixed toward `ink` until it holds 4.5:1 on `glass`; `onAccent` is whichever of `glass` and `ink` holds 4.5:1 on it; hover and active are built from `accent` the way the neutrals build theirs; the error pair the same way from `m3error`.

### 3.2 One fade for the whole set

`BarScheme` keeps `flipped` as the target and gains an animated `tone` (0 the theme's set, 1 the flipped set). Every token is the mix of its two ends at `tone`. One animation on `tone` moves the background, text, icons and controls together; no widget needs a `Behavior` of its own, and a widget that has one on a scheme colour loses it (a second ease on top of the first lags).
The surface colour gets the same treatment: one animated value that the background, the hug corners (`Bar.qml:219,241`) and outside readers all take.
The role is the effects role, `Appearance.animation.elementMoveFast`: 200 ms, and 100 ms or less with Reduce Motion.
`tintOver` and the two probes in `BarContent` keep working on the discrete tone; only what is drawn fades.

### 3.3 The registry

A singleton, `services/BarSurface.qml`: each bar window registers under its screen's name and leaves on destruction. `BarSurface.bars[screenName]` is the bar window or undefined; the map is replaced, not mutated, so bindings follow. A reader takes `barScheme`, `barGlass`, `barSurface`, `barWallpaper` from it exactly as a child of the bar does today.

### 3.4 The runtime file, for Kiri

`$XDG_RUNTIME_DIR/koompi-bar-surface.json`, for the focused screen's bar, written whole and renamed into place when a value changes (targets, not animation frames), removed when the shell exits cleanly:

```json
{"version": 1, "pid": 1234, "solid": false, "flipped": true,
 "surface": "#f6f8fb", "alpha": 0.45,
 "ink": "#141816", "subtext": "#40444a", "accent": "#5b4a8a", "on_accent": "#f6f8fb", "error": "#b3261e",
 "bar_height": 40, "fade_ms": 200}
```

`pid` is the shell's, so a reader can tell a stale file from a live one the way the shell checks `kiri-voice.pid`. `fade_ms` is the effects role's duration at the time, so a reader honours Reduce Motion without knowing about it. With no bar on the focused screen, or the bar drawn with no background, the file is removed.

### 3.5 Layer rules

`quickshell:island` gets `ignore_alpha = 0.2`, beside the bar's. `kiri-voice` gets `blur` and `ignore_alpha = 0.2`; it has no effect until Kiri sets that namespace and stops being opaque.

### 3.6 A window under the bar (job T1, 2026-12-06)

With `bar.smartTransparency` on, a window on a shown desk that reaches under the bar takes its glass solid. The window list is koompi-shelld's, which refreshes on the compositor's socket2 events, and Hyprland sends none when a floating window is moved: checked nested, 20 rounds, the window kept where it was put (`hyprctl clients` said y 12 under a 40 px zone) while the bar stayed glass. So while a floating window is shown and the glass is in play, the bar asks Hyprland for the windows every half second (`Hyprland.refreshToplevels`) and takes a floating window's place from that answer (`modules/koompi/bar/BarUnder.qml`); tiled windows keep the daemon's list. `tests/test_bar_surface.sh` runs the case nested with the real daemon (`tests/bar-float-session.sh`).

## 4. The island (job B)

- **Fill, attached.** The bar's own surface as the bar draws it (`barSurface`), every frame of its fades: the bar's glass at the bar's tint, or its solid surface. Never a tint of its own: one that rose to what the wallpaper band under the island asked drew a line at the bar's lower edge over a band busier than the strip (job P, 2026-12-05).
- **Text and controls** read the bar's scheme through the registry. Map: `colOnLayer0` to `fg`, `colSubtext` to `subtext`, the two bar element tokens to `element` and `elementActive`, `colOutlineVariant` to `separator`, the primary family to the accent family, error to the error pair. Detached, the island reads the theme as today: one object, `island.scheme`, answers for both cases so a page never asks which.
- **Every text and icon sets a colour.** `StyledText` defaults to `m3onBackground` (`modules/common/widgets/StyledText.qml:21`); on flipped glass an unset one is light on light. Shared widgets the island uses take a colour passed in.
- **Attached to detached is a morph**, not a swap: fillet to zero, the offset to the gap, the top corners to the card's radius, the fill from the bar's surface to `colLayer0`, the border and shadow fading in. One shape draws both.
- **The error peek** keeps its red plate.
- **The tab.** Attached, the island rests as a small tab hanging from the bar's lower edge at the centre: the bar's own fill in the open island's shape at a smaller scale, a 6 px concave fillet each side where it meets the bar and an 11 px corner below it (the most a 17 px height leaves), 45x17 and 57 wide at the bar, with one glyph in `fg`, a down chevron (`keyboard_arrow_down`, up under a bottom bar). 2026-12-05, the founder: the half logo in the bar "isn't useful. best to have it as island below the bar"; 2026-12-06, on the first tab, square on the bar with the KOOMPI star in it: "the design of this island isn't really fit. make it look the same as other. has some radius", and "don't need to use koompi mark on that island": the logo is the apps button and is not repeated. The chevron fades as the page comes in and does not turn while the island is open: open, the place it was is the page's padding, and a second glyph fading in there would be a second motion. Nothing of it is drawn inside the bar. It is the island's resting shape in the island's own window, which keeps to no zone: tiled windows are not pushed down. A click toggles the island; the tooltip names the shortcut from the bind and opens under the tab; hover does not open it. Opening grows the tab into the island in the one shape, and a peek grows from it and returns to it; with Reduce Motion the shape changes at once and only the page and the chevron fade; the fillet and the corner ease from the tab's to the island's on the same progress as its size. The input region at rest is the tab's width and 24 px down from the bar's edge, a full pointer target (the drawn tab is 17 px). Over a maximised window (its top at y 46, under a 40 px bar and 6 px gaps; measured nested, job T1) it takes the top 18 px of the window at the centre, 45 px wide: the 11 under the drawn tab, as before, and 7 below it. No tab when the island is not attached or over a fullscreen window; under a bottom bar it stands on the bar's upper edge. `island.tab` turns it off. 2026-12-08, the founder: "we don't need the island bump there all the time. users know when and how they pull the island when they do super+m": the tab is off by default from then (a migration turns off a saved `true`, the old default), so at rest nothing hangs under the bar and the island, attached, comes out whole from under the bar and goes back; Settings still turns the tab on.
- **`BarCutFill`** (`modules/koompi/bar/BarCutFill.qml`) is the fill of a surface cut from the bar, and the scheme to paint on it. Flush with the bar (the bar's menus and the tray list) it is the bar's own surface every frame; floating clear of it (the bar popups, the right panel, job H) it is the bar's glass at the tint its band asks. The attached island reads `barSurface` itself.

- **The bar's floor** (`modules/koompi/bar/BarFloor.qml`, `BarHang.qml`; job T1, 2026-12-06). What hangs flush from the bar (the attached island, the apps card, the global menu and its submenus, the window actions, the tray list) is drawn at the bar's tint, which is chosen for the strip under the bar. While one is out it registers with its screen's bar (`BarHang`, through the window's `barFloor`) with the band of screen it covers, and the bar's tint has a floor: the least, in twentieths, at which that surface's `fg` and `subtext` keep 4.5:1 over the worst of that band (`BarScheme.tintUnder`). The bar and what hangs from it rise together on the bar's one fade (`elementMoveFast`, 100 ms with Reduce Motion), from the frame the surface starts out, and fall back from the frame it starts back; the surface is the bar's surface every frame, so there is still no step at the join. With nothing hanging the bar is at its own tint. The runtime file (`koompi-bar-surface.json`) carries the floored alpha while something hangs.

Trade-off accepted: while something hangs over a band busier than the strip, the bar's whole strip is denser than its own wallpaper asks. Album art and lyrics on light glass in dark mode over a bright wallpaper.

## 5. The right panel follows the bar (job H)

The planner's default was to leave the panel's colours: it floats, and a light 400 by 1150 panel beside dark windows is a glare slab. The founder compared the two in a screenshot (the island one flat surface; the panel a translucent wash with a lilac outline, six full-accent tiles, two cut labels and squeezed notifications) and picked "follow the bar".

- **Fill.** `BarCutFill` with the panel's band: the bar's glass at the band's tint, or the bar's solid surface. No `colLayer0` wash. A layer rule for `quickshell:sidebarRight` at `ignore_alpha 0.2`, so the glass blurs as the bar's does.
- **Colours.** The bar's scheme through the registry, the theme's tokens when that screen has no bar. Shared widgets the panel draws through (notification rows, slider, dialog buttons and list items, text field) take an optional colour; the notification popups keep the theme.
- **No outline.** The `colPrimary` focus outline goes; the focused control shows its own ring.
- **Calm tiles.** Off: an `element` plate. On: an `elementActive` plate with the icon in `accent`. No full-accent plate.
- **Room.** A bounded grid, the rest one step away; the notifications get at least half the panel at 1920x1200; no label cut in English, Khmer or German.

Accepted with it: in dark mode over a bright wallpaper the panel is light glass with dark text, as the bar and island are.

### 5.1 Flush from the bar (job R1, 2026-12-06)

The founder, 2026-12-06: "apply the island design like launcher to the right sidebar too", then "change the float design of the right sidebar to match the design of the launcher but longer in height to fit the contents and components in it".

- **Surface.** Attached, the panel is the bar's own surface (`barSurface`, every frame of its fades), not a band tint of its own: flush against the bar's lower edge and the screen's right edge, no gap, no edge, no outline. This replaces the first bullet above while the panel hangs from a bar; `BarCutFill` with the panel's band, and a 1 px separator edge, remain its fill only where it floats (a floating, hidden, bare or vertical bar, no bar, a fullscreen window).
- **Shape.** `modules/koompi/bar/BarHungShape.qml`, the apps card's shape for either side: square on the bar, on the screen's edge and over the bar's hug corner, a concave fillet where the inner side leaves the bar and where the foot meets the screen's edge, a round far corner. The apps card is drawn by the same file, unmirrored; `LaunchpadShape.qml` is gone.
- **Height.** What it holds asks for a height (`SidebarRightContent.natural`: the header, the quick settings, every notification; a drawer page when one is open and taller), and the card takes it, up to the window less the foot's fillet. Past that the notifications' room scrolls, never under a third of the card, as before. The content is laid out at the height the card is going to and the card's lower edge eases over it on `elementMove`, so nothing but that edge moves.
- **Width.** 436 px, the apps card's, so left and right are a pair of the same column; the controls had 405 px inside the old floating card, and every tile, row and notification gains the 31 px. The cost is the pinned panel's: it takes 26 px more from the windows beside it.
- **Pinned.** Docked on the top layer with the bar, flush too; it keeps exactly its own width from the screen's edge.
- **The bar's tint.** The panel's text is drawn on the bar's tint, which is chosen for the strip under the bar. `SidebarRightWindow.hang` is a `BarHang`, the one in the panel's window, so while the panel is out the bar's tint has a floor at what the panel's band asks, and its text keeps 4.5:1 over a wallpaper split under the bar (`tests/test_right_panel_flush.sh`). Pinned, the panel is out for as long as it is shown, and so is the floor.

## 6. Kiri's dictation pill (job C, blocked)

- `theme.rs` reads the runtime file when the pill shows and watches it while it is up; with no file, a stale `pid` or an unknown `version`, it falls back to matugen as today.
- Step 1, solid: `surface` at alpha 1, `ink` text, the bar's accent for the dot and the waveform. This builds on the founder's `SURFACE_ALPHA = 1.0`.
- Step 2, glass, on its own commit and verified on its own: the namespace `kiri-voice`, the file's `alpha`, and the layer rule from 3.5. The claim to prove before it is kept: with `xray`, the blur paints wallpaper over the bar's icons under the pill, so nothing ghosts. If it ghosts, step 2 is dropped and step 1 stands.
- A colour change while the pill is up fades over `fade_ms`, the Cairo-drawn ears included.

Later, not in this campaign: dictation drawn by the shell as an island peek, Kiri drawing nothing when the shell is up. Done since, by 6.1; the pill above is now what Kiri draws only where the shell does not.

### 6.1 Dictation in the island (job K1, 2026-12-07)

The founder, 2026-12-07: "like right sidebar, please apply to kiri too", then "color and design to it". Chosen: while the shell runs, the island shows the session and Kiri draws nothing; Khmer stays off until it has a model.

- **The channel.** `kiri voice` connects to `$XDG_RUNTIME_DIR/koompi-dictation.sock`, served by `services/Dictation.qml` (Quickshell's `SocketServer`), and writes one JSON object per line. A socket and not a runtime file: the level comes 20 times a second, and a Kiri that dies, crashed or killed, closes its connection in the kernel, so the shell knows at once with no polling process, no timer and no pid read from `/proc`. The bar's Kiri light reads the same session; its 2 s `pgrep` of `kiri-voice.pid` is gone.
- **The handshake.** Kiri says `{"kiri":1,"pid":…,"lang":"en","state":"starting"}`. The shell answers `{"koompi":1,"draws":true}` when the island is there to draw it and the screen is not locked, else `draws:false`. Kiri waits 300 ms for the answer. It draws nothing only on `draws:true`: no socket, a stale one, no answer, `draws:false` or a write that stalls for 100 ms (it then shows its pill mid-session) all leave Kiri drawing its own pill. A session the shell declined is never also peeked.
- **The lines.** `{"state":"listening|transcribing|typing|no_speech|cancelled"}`; `{"level":0..1}` at 20 Hz while listening, normalised to Kiri's speech peak; `{"partial":"…"}` as the live preview firms up; `{"state":"done","text":"…"}` once the text is typed; `{"state":"error","reason":…,"lang":…,"fix":…,"message":…,"hint":…}`, where `reason` is one of `no_model`, `model_failed`, `mic`, `mic_busy`, `paste_failed`, `crashed`, `fix` the command that fixes it (`kiri model download parakeet`), and `message` and `hint` Kiri's own words for a shell that does not know the reason.
- **The peek.** `peek/DictationPeek.qml` holds the peek (`stays`) from the hello to the session's last word, built from the peek's own parts in `peek/DictationRow.qml`: a mic glyph, the level as the peek's bar in the bar's text colour, and the words so far on one line, the newest kept in view (elided at the start) at the peek's widest from the first word, never narrowing within a session. Then "Transcribing"; the text typed beside a check for 1.2 s; "Didn't hear anything" for 1.6 s; an error in plain words with its fix on the line under it for 6 s, the Khmer one saying there is no Khmer speech model. A cancel takes it down at once; a Kiri that dies, within the time the kernel takes to close its socket.
- **Colour.** No plate and no accent: the island's own surface, the bar's text and subtext. While the mic is live, and for an error, the glyph takes the bar's recording-light colour (`error`), as the bar's own dictation light did; at 3:1 it is a graphic, and the words beside it carry the meaning.
- **One surface.** The bar's dictation light shows a running session only while the island does not: the island open (a peek never covers it), another peek in front for its moment, or a session the shell declined. Volume and the other display peeks have their moment in front and the dictation comes back after; a notice waits behind it.
- **Khmer.** With no Khmer model, Kiri's preflight says so before it records anything, and its daemon refuses Khmer when only the English engine could answer, so no Khmer audio reaches the English model.

Tested by `tests/test_island_dictation.sh` (the shell against a stand-in Kiri, `tests/kiri-standin.py`) and `tests/test_island_dictation_session.sh` (nested: every state in every look, and the real Kiri with stand-ins for its microphone and its typing). The Kiri side is in the Kiri repo: `src/ui/shell.rs` and `docs/dictation-pipeline.md`.

## 7. Ask and the assistant on ChatGPT (jobs D and E)

### 7.1 What OpenAI's public pages say

Read 2026-12-03 through a summarising fetch, so each line is to be re-read by the worker before it is built on.

- Confirmed by `scripts/ai/chatgpt_auth.py` and `docs/design/ai-agent-plan.md:46`: the sign-in flow, scopes, `resource=https://api.openai.com/v1`, inference on `POST /v1/responses` with `stream: true`, `store: false`.
- From `developers.openai.com/siwc/token-sharing-open-source/models-and-inference`: models are listed with `GET https://api.openai.com/v1/models` and the same bearer; the answer has a `models` array; keep entries whose `visibility` is `"list"`; show `display_name`; send `slug` as `model`; refresh when the account changes. No default model is recommended.
- From `developers.openai.com/siwc/ui-ux-guidelines`: the button says "Continue with ChatGPT" (already so); "Using ChatGPT plan" shows near the composer or model selector (already so in `ChatStatusBar.qml:189` and the picker); a "Manage usage" link goes to `https://chatgpt.com/settings/usage`; on the first sign-in only, a note says eligible requests will use the plan; plan use is the user's opt-in and distinct from any charge of ours.
- Guesses until a real sign-in: the exact field names beyond `slug`, `display_name` and `visibility`; whether the list pages; which ids a given plan returns; the error bodies in `request-errors.js`.

### 7.2 Sign-in ends with a model (job D)

- `chatgpt_auth.py models` prints the plan's listed models as JSON, slug and display name, no token; it exits as `token` does (3 no plan scope, 4 sign in again, 5 unreachable).
- `ChatGptAccount` holds the list, refreshed after a sign-in and when Settings opens; `manageUsageUrl` is set.
- Settings, AI, ChatGPT plan: a list to pick from replaces the typed id. Picking writes `ai.planModel` and the matching `ai.extraModels` entry. The typed id stays as the fallback when the list cannot be read.
- The first sign-in shows the note once.

### 7.3 Automatic (job E)

- `Persistent.states.ai.model` may be `"auto"`. Then the effective model is the picked plan model when all hold: `Network.linked && !Network.captivePortal`, signed in with plan usage, a plan model picked, and no hold from a recent failure. Otherwise it is the model on this computer. `Network.connected` is not used: its check is a plain-HTTP fetch and reads "limited" where port 80 is blocked.
- `Ai.getModel()` answers with the effective model, so Ask, the window, the labels and "Open in window" agree without knowing about routes.
- The route is decided when a message is sent and does not change while an answer streams.
- When a request on the plan fails before any text arrived because OpenAI could not be reached, or the plan's limit is used up, the same message is sent once to the model on this computer and one line says so: "Couldn't reach ChatGPT. Answered on this computer." or "Your ChatGPT plan's limit is used up for now. Answered on this computer." A used-up limit holds the route local until the reset the error names, or fifteen minutes. A sign-in that ended, or one without plan usage, does not fall back: it needs the user, and the existing messages say so.
- The picker's first row is Automatic, and says under it where the next message will go and, when that is this computer, why ("Offline", "Not signed in to ChatGPT", "No plan model picked", "Plan limit reached").
- Settings has one switch beside the picked model, "Use ChatGPT when online"; it is turned on when the founder picks a plan model for the first time. Picking a model by hand in the chat pins it, as today.
- **Privacy.** With Automatic on, questions, and the memory and context sent with them, go to OpenAI when online. The place a message will go shows before it is sent (Ask's `where` label, the window's status line), and the first-sign-in note says it in one sentence.
- Risk to test: the two routes use different API formats, and tools are keyed by format (`services/Ai.qml:79`), so a thread that changes route between messages needs a tool call on each side.

## 8. Motion (every job it touches)

"Make sure the animation must be smooth when switching."

- **M1.** The bar's colour set fades as a whole: background, text, icons and controls share one progress. Nothing jumps when the bar goes glass to solid or flips tone. (A)
- **M2.** The island fades in step with the bar, same role and same timing, and morphs between attached and detached. (B)
- **M3.** Kiri's pill fades to new colours over `fade_ms`, its Cairo-drawn corners included. (C)
- **M4.** The route label, in Ask and in the window, changes with a short fade. (B for Ask's label, E for the window's)
- **M5.** Every switch runs on an `Appearance.animation` role, 200 ms or less (`tests/test_motion.sh`). With Reduce Motion a colour or a fade takes 100 ms or less and a move takes none.
- **M6.** A glass fade never crosses the blur cutoff: the surface's alpha stays at or above its layer's `ignore_alpha` (0.2) from the first frame to the last, so it never flashes clear. The one exception is `bar.showBackground` going off, which ends transparent by design.

Proof, per job: a test that samples the animated values every frame in the real component and asserts one shared progress, a landing inside the budget, both Reduce Motion cases and the alpha floor; and a frame sequence from the nested harness (`.work/tools/hyprshot.sh`) read by the worker for a jump at the start, a flash in the middle or a snap at the end. If the harness cannot take frames closer than the fade is long, the report says the real spacing and the timing rests on the sampled test.

## 9. Jobs

| Job | Title | Depends on | Wave |
| --- | --- | --- | --- |
| A | The bar's surface, shared and fading | none | 1 |
| D | ChatGPT sign-in ends with a model | none | 1 |
| G | Tray icons you can tell apart; a low-battery notice that leaves | none | 1 |
| B | The island on the bar's surface | A | 2 |
| E | Automatic: ChatGPT when online, this computer otherwise | D | 2 |
| F | The assistant window says less | E | 3 |
| I | The tray in one button, every app named | A, G | 2 |
| H | The right panel follows the bar, clean, with room for notifications | A, B | 3 |
| C | Kiri's pill in the bar's tone | A, the founder's Kiri commit | when unblocked |

Owned files, steps and acceptance: `.work/BACKLOG.md` and `.work/jobs/`.

## 10. Other improvements, with their evidence

1. **Tray icons are black squares** (G). Live screenshot: three of five. `bar/SysTrayItem.qml:96-113` overlays the opaque ink on the whole icon, so an icon with a background plate becomes a filled shape; `tray.monochromeIcons` is on by default.
2. **The assistant shows its plumbing** (F). Live screenshot of the Intelligence window: raw `called set_owner_name {...}` lines, a code block headed "None" with line numbers for a one-line task, "AGENT · 0.00", and "Nothing backed this answer" on a greeting.
3. **The model's name three times** (F): the status pill at the top (as the raw id, overlapping the first message), the header of every answer, the composer's button.
4. **After sign-in nothing happens** (D).
5. **The low-battery notice stays** after the battery is at 80% (G). `services/Battery.qml:55-64` sends it and nothing withdraws it.
6. **The right panel squeezes notifications** (H): at 1920x1200 quick settings takes about 780 of 1150 px, five notifications share the rest and the fifth is cut; two tile labels are cut.
7. **The tray says nothing** (I). Live screenshot after G was planned: five grey marks the size of a letter (three squares, an "A", an asterisk). G stops the squares; the names are the fix, and the bar has no room for five. One button lists the apps by name in their own colours; pinning keeps an app on the bar. The default turns to "unpinned unless pinned", with the input method pinned.

## 11. Risks

- A widget keeps its own `Behavior` on a scheme colour and lags behind the rest (A greps for it; M1's test catches it).
- An island text with no colour set, light on light (B's static test and flipped screenshots).
- The glass step for Kiri ghosts after all (C, step 2 is separable).
- The first real sign-in returns bodies the stand-in did not (D and E are built on recorded shapes; the live step in the BACKLOG checks each).
- A thread that changes route mid-conversation trips on tool formats (E's test).
- `ModelRegistry.qml` (399 lines, listed at 403), `Requester.qml` (393) and `Ai.qml` (389) are at the file cap: Automatic lives in a new file.

## 12. Open, for the founder

- The real ChatGPT sign-in and the model pick: a live step after deploy.
- The right panel: answered 2026-12-03, it follows the bar (section 5).
- Committing the Kiri work, which unblocks C; then solid or glass, by looking.
- Whether Automatic turning on at the first model pick is right, or it should wait for the switch.
