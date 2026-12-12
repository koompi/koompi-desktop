# J5. LocalSend

Rules: `jobs/CONTRACT.md`. Reason: `docs/design/omarchy-4.6-2026-12.md:79` (G4: send files to and from a phone on the same network). No program of ours.

## Facts the lead checked

- `pacman -Si localsend` finds nothing: it is AUR only (`localsend`, `localsend-bin`).
- `sdata/dist-arch/koompi-apps/PKGBUILD` already depends on AUR `google-chrome` and `brave-bin` ("Both from the AUR").
- The firewall profile already opens 53317 tcp and udp (`koompi-sysdefaults`, `[KOOMPI-LocalSend]`). Confirm it is applied, not only shipped.
- Search shows installed apps by their `.desktop` entries; `dots/.config/quickshell/koompi/services/commandTree/Entries.qml` holds the search's own commands.

## Decided

1. `localsend-bin` in `koompi-apps` (no compile at install), and in the git route's AUR app list if one exists (find how setup installs google-chrome).
2. No panel button. People find it by search: make "send", "share", "phone" and "AirDrop" find LocalSend. Prefer the app's own `.desktop` keywords if search reads `Keywords=`; otherwise one entry in `Entries.qml` that launches it when installed and is hidden when not.
3. The manual says where it is, in one line (`git grep -n -i 'kde connect' docs/manual` for the place).

## Owns

`sdata/dist-arch/koompi-apps/PKGBUILD`, the setup app list it mirrors, `dots/.config/quickshell/koompi/services/commandTree/Entries.qml`, the manual line, and new `tests/test_localsend*.sh`.

## Done means

- A test: the package lists `localsend-bin`; a search for "airdrop" and "send" finds LocalSend when its desktop file is present (stub one), and nothing when it is not.
- The sudo line for the founder (`paru -S localsend-bin` or the setup route), and that the port is open on his machine (read-only check).
