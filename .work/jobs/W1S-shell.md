# W1S: the shell, dead QML out, six visible bugs fixed

Contract: `.work/jobs/CONTRACT.md`. Evidence: `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/A.md` (A1-A53), `E.md` (E17, E18, E23), `D.md` (D5); the auditor's scan scripts and raw lists are in `/home/userx/.tmp/AUDIT-handoff/A/work/`. Handoff dir: `/home/userx/.tmp/W1S-handoff/`. Paths below are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.

## Your IDs

Part 1, fixes, each with a test that fails without it:
- **A12** the weather tile always shows a cloud: the icon is hard-coded (`WeatherTile.qml:18`), and 12 fields `Weather.qml` fetches are never shown. Show the real condition's icon; stop fetching what nothing shows.
- **A41** two strings never translate: a stray space breaks the key match (`AiChat.qml:85`, `TrustLedger.qml:94`, `FeedbackService.qml:129`).
- **A37** 45 `console.log/info/debug` and 11 `print(` lines in live code; one logs a notification's command line on every action (`services/Notifications.qml:92`). Keep a line only where it reports a failure someone would need (then as `console.warn`), and say which you kept.
- **E23** the bar's one button shows the distribution's logo (`bar.topLeftIcon: "distro"`, `Config.qml:336`): the Arch logo on a plain Arch install, while About and the tour call it the KOOMPI logo. Default to KOOMPI's. If a Settings row lets a person pick the icon, a saved `"distro"` may be a choice: leave saved values and report; if no row offers it, migrate saved `"distro"` per `docs/agents/migrations.md`.
- **E17** six tour steps describe the old desktop (`modules/koompi/tour/steps.js`). Make them say what is on screen now (`docs/navigation.md` and `docs/manual/` describe it; check against the code, not the docs). Plain, short words.
- **E18** the welcome notice names a button that is gone (`welcome.qml:344`). Fix the wrong part only; the welcome window's future is Part 3, decision 5.

Part 2, delete:
- **A1-A4, A18** 16 QML files nothing reaches: 13 in `modules/common/widgets/`, `ImageDownloaderProcess`, `AdaptedMaterialScheme`, `bar/Resources.qml` with `bar/Resource.qml`.
- **A5-A9** 20 Config keys nothing reads. Say for each what an existing user's `config.json` keeps and whether that matters.
- **A10, A11, A13** 3 GlobalStates entries, about 75 properties and functions, 27 Appearance tokens.
- **A17** 7 assets. **A16** 42 orphan translation rows, through `translations/tools/manage-translations.sh` as `docs/agents/translations.md` says (grep each key's exact text across the tree first); **A26** the duplicate translation README.
- **A38, A49** commented-out code and TODO debris.
- **A44 with D5** `SearchBench.qml` (loaded at every start) and the search bench, `tests/bench/search/` (1.3 MB), with `tests/test_search_bench_parity.sh` and whatever else only serves them.
- **A43** `panelFamilies/` wraps one family: fold `KoompiFamily` and `PanelLoader` into `shell.qml`. Every panel must still load: render and read the log.
- **A36** `ConflictKiller`, **A48** the WARP toggle: both serve tools nothing installs. The auditor marked them likely; prove them dead or leave them and say why.

Translations: you own `translations/*.json`. For strings you change or add (E17, E18, A41), add the English keys with the tool; leave other languages' values to the lead's translation pass and name the strings.

## Yours

`dots/.config/quickshell/koompi/**` except `services/ShellServices.qml` (W1N's); `tests/bench/search/**`; the tests that load or assert what you delete or fix; doc lines that describe only what you delete.

## Not yours, though close

Part 3 stays as it is: the vertical and bottom bars and the Float, Rect and autohide variants and their keys (1); `koompi windows` stacking (2); the bar's scroll wheels and the hot corner (3); the island's Ask and the assistant (4); the welcome window and the tour's structure (5); the "/" commands and search's `translate` (7); the island's Ask/Translate buttons and plain-Tab (8); night light, keep awake, power and charge-limit doors (9); Settings rows (10); the periodic table, Work safety, test binds (11); Google Lens (12); the "Generate with Gemini" button (21); Han and Roman desk numerals (22). Every A ID not listed above is a later wave. `services/ShellServices.qml` is W1N's.

## Proof the lead will want

- Before your first delete and after your last: the shell loads with no new warning. `shellshot.sh` and `hyprshot.sh` runs opening the bar, the island (each page), the apps column, the right panel, Settings (each page you touched), the tour and the welcome window; every PNG read, every log grepped.
- The tests that cover what you touched (`grep -l` each deleted name in `tests/`), `test_translation_keys.sh`, `test_file_length.sh`, `test_motion.sh` if you touched an animation.
- For E17 and E18, the new words side by side with the old, and a shot of each tour step.
