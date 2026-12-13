# From the founder's desktop to KOOMPI OS 1.0

Written 2026-12-13 from Fable's review, which the founder asked for ("review the whole desktop work ... convert this live system into an installable linux system with its desktop ui and environment. what to add and what to remove"). The lead re-checked the starred facts. Decisions marked **Rithy** wait on the founder.

## Where it stands

The desktop is ahead of the OS: one good desktop on one Lenovo laptop, and an ISO that makes each buyer's machine build that desktop from source at first boot. The work to 1.0 is packaging, updates, rollback and hardware, not features.

- * The founder's machine is ext4 (`/` and `/home`), no snapper, no grub-btrfs; the ISO makes btrfs with optional LUKS. Rollback, encryption and first boot are never used daily.
- * First boot builds: `sdata/dist-arch/iso/koompi/airootfs/usr/share/koompi/firstboot/firstboot` opens a passwordless sudo window (`:52`) and says "15-40 minutes" (`:76`); it clones `main` and runs `install.sh -y` online. AUR packages build unsigned on the user's machine; agent CLIs come by npm and curl.
- * `installer/src/post_install.sh` is run by nothing (installer/README.md:109 says so), so an ISO install gets no snapper, grub-btrfs, ufw rules or KOOMPI os-release.
- * `/etc/os-release` ("KOOMPI OS", `ID=arch`) is owned by no package; SDDM and plymouth themes exist only on the founder's machine.
- * 34 recipes under `sdata/dist-arch`; `./setup` uses 16 as dependency metas; `koompi-shell`, `koompi-session`, `koompi-branding`, `koompi-sysdefaults` and the editions have never been built. `build-packages.yml` ("SKELETON") and `installer.yml` are disabled; Tests, the ISO build and the ISO install test are active.
- No KOOMPI model's DMI strings are recorded (`sdata/hardware/all.sh:5-6`); the ISO was tested in QEMU only. Nothing is pinned (archinstall, no Arch snapshot); `main` is the release, with no tags or channels.

Top risks to shipping: no way back from a bad update on an ISO install; first boot failing on poor internet or an AUR break; unknown behaviour on KOOMPI laptops; Arch rolling under an unpinned Qt/Quickshell pair; no signing chain; no Khmer UI.

## Decisions for 1.0

| Area | Decision |
|---|---|
| Base | Arch plus one signed `[koompi]` repo; no fork of core. Arch through dated snapshots promoted after the suite passes (decision 7). `ID=koompi`, `ID_LIKE=arch`. |
| Packaging | Packages own the shell, session, services, plugins, branding and system defaults under `/usr` and `/etc/xdg`; the home holds only user state. `./setup` becomes the developers' tool. |
| AUR and apps | AUR dependencies built into `[koompi]`. One free browser by default (**Rithy**: which). |
| First boot | The installer makes the account; first boot is a login in under two minutes, no build, no sudo window. A second account gets the full desktop. |
| Installer | Keep the Zig screens over archinstall; pin archinstall; packages on the ISO for an offline install; the post-install work done by packages or the installer, not an unused script. |
| Updates and going back | One route: `koompi update` wraps pacman against the stable snapshot, snap-pac before and after, the post-check, automatic rollback; `/boot` inside `@`. The git go-back stays for developers. |
| Hardware | Each KOOMPI model's DMI and quirks recorded; a real-hardware install checklist is a release gate (**Rithy**: which models are in 1.0). |
| Secure Boot, encryption | LUKS as today; 1.0 documents "Secure Boot off"; signed UKI and TPM unlock after the repo key exists. |
| Crash reports | Opt-in, asked once, signature only, to a private KOOMPI Cloud endpoint (self-healing I3; **Rithy**: D1, D2). |
| Channels | `dev` to a testing repo to a stable repo; tagged releases; a monthly ISO; a nightly nested suite off the founder's machine. |
| Legal | GPL-3.0 with credit to end-4 is in order. Open: font licences (`ttf-koompi-*`, Google Sans Flex), proprietary browsers, the KOOMPI trademark, `.github` templates still pointing at end-4. **Rithy**: who holds the signing key, where the repo is hosted. |
| Khmer | Proposed: still last, but the last gate before 1.0, not after it (**Rithy**). |

## Add, ranked

1. Signed `[koompi]` repo and `koompi-keyring` (M). Done: a clean Arch VM adds the repo, installs `koompi-desktop-hyprland`, logs in.
2. Package-owned desktop (L). Done: `pacman -Qo` owns every shipped file; a second account logs into the full desktop.
3. Snapshot channel with promotion (M). Done: a snapshot with a failing suite never reaches stable.
4. ISO from packages, offline (M). Done: `iso-install-test` passes with the network cut; first boot under 2 minutes.
5. Rollback on ISO installs (M). Done: a test breaks an update and the machine boots back by itself.
6. KOOMPI hardware table and checklist (S-M).
7. The founder's machine reinstalled from the ISO (S, when 4 and 5 hold), so he uses what ships.
8. Branding packaged (S). Done: a fresh install shows KOOMPI at boot, in the greeter and in os-release.
9. Opt-in crash reports (M).
10. The Khmer floor: installer and first run in Khmer, the paste-under-Khmer bug closed (M).

## Remove, ranked (each **Rithy** before it goes)

1. The git route for users: first-boot clone, paru on user machines, the sudo window, old migrations; `install.sh` refuses outside a developer checkout.
2. The KDE edition (`koompi-desktop-kde`, `koompi-plasma`, `koompi-kde-config`) and "Hyprland + KDE editions" in `CONTEXT.md`.
3. The default app pile: two proprietary browsers, three terminals, the agent Workbench and zed by default; one browser and one terminal, Workbench an optional group.
4. Runtimes fetched into the home at install (`uv tool install`, npm agents).
5. `verticalBar` (771 lines, off on the founder's machine).
6. `welcome.qml` beside firstrun and the tour.
7. Inherited dependencies with thin use (wlogout, fuzzel, starship, swappy, the plasma-browser-integration offer), each grepped first.
8. The 13 inherited translations until someone owns them; English and Khmer ship.
9. The unconsumed `session` crate, stale N4 lines, parked SD docs, `docs/brainstorm`, the unbuilt glossary: to the vault.

## The plan to 1.0

- **P1, next: the package builds the desktop** (roadmap phase 2, widened): one Cargo workspace and pinned toolchain (drop the `session` crate); `koompi-shell` builds shelld, the menu daemon and the CLI, QML finds `/usr/lib/koompi` first; both Hyprland plugins packaged with a build check; `build-packages.yml` on, every recipe in a clean chroot on each push (the KDE three dropped if Rithy agrees); branding and system defaults from packages; a test that the git route and the package route install the same files.
- **P2: signed repo, snapshots, the package-owned shell** (phase 4); the founder's machine moves to packages.
- **P3: ISO from packages, rollback, the hardware gate**; 1.0-beta on ten KOOMPI laptops.
- **P4: Khmer, crash reports, channels**; then 1.0.
- After 1.0: N5's rest, N6, N7, Secure Boot, KOOMPI Connect, Bon.

Where this differs from `docs/roadmap.md`: packages before N5 (the shell already restarts itself and the menu daemon is already a service), phase 5 is not a 1.0 gate, and Khmer as the last gate before 1.0.
