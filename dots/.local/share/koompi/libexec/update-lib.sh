# shellcheck shell=bash
# Sourced by libexec/update and bin/koompi-reload, never run. Messages, the
# process helpers, the J24 guards (audit O02 O10 O21) and the config merge.

if [[ -t 1 ]] && [[ -z "${NO_COLOR:-}" ]]; then
    C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
    C_BLUE=$'\e[34m'; C_CYAN=$'\e[36m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'; C_RST=$'\e[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_CYAN=''; C_BOLD=''; C_DIM=''; C_RST=''
fi

step() { printf '\n%s==> %s%s\n' "${C_BOLD}${C_CYAN}" "$*" "${C_RST}"; }
info() { printf '%s  ->%s %s\n' "${C_BLUE}" "${C_RST}" "$*"; }
ok()   { printf '%s  ok%s %s\n' "${C_GREEN}" "${C_RST}" "$*"; }
warn() { printf '%s  !!%s %s\n' "${C_YELLOW}" "${C_RST}" "$*" >&2; }
die()  { printf '%s  xx%s %s\n' "${C_RED}" "${C_RST}" "$*" >&2; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

: "${DRY_RUN:=false}"

run() {
    printf '%s     $ %s%s\n' "${C_DIM}" "$*" "${C_RST}"
    [[ "$DRY_RUN" == true ]] && return 0
    "$@"
}

# kept in step with sdata/lib/common.sh, which the installed scripts cannot source
# this session's processes of a binary: same uid and XDG_RUNTIME_DIR. A nested test shell runs with a
# runtime dir of its own (tests/run.sh, the hyprshot and shellshot tools), and a restart must not kill it
# The kernel keeps 15 characters of a process name and pgrep -x on a longer one matches nothing, so a
# longer name (koompi-global-menu-daemon) is looked up by its first 15 and confirmed on argv[0].
session_pids() {
    local pid rt argv0
    while read -r pid; do
        [[ -n "$pid" ]] || continue
        if (( ${#1} > 15 )); then
            argv0=""
            { IFS= read -r -d '' argv0 < "/proc/$pid/cmdline"; } 2>/dev/null || true
            [[ "${argv0##*/}" == "$1" ]] || continue
        fi
        in_menu_unit "$pid" && continue
        rt="$(tr '\0' '\n' 2>/dev/null < "/proc/$pid/environ" | sed -n 's/^XDG_RUNTIME_DIR=//p')"
        if [[ "$rt" == "${XDG_RUNTIME_DIR:-}" ]]; then printf '%s\n' "$pid"; fi
    done < <(pgrep -u "$(id -u)" -x -- "${1:0:15}" 2>/dev/null)
    return 0
}

# koompi-global-menu.service's daemon outlives the shell: systemctl restarts it, a shell restart never stops it.
# Only the shell's own child, its fallback where the unit is missing, is this session's to stop.
in_menu_unit() {
    local cgroup=""
    cgroup="$(cat "/proc/$1/cgroup" 2>/dev/null)" || return 1
    [[ "$cgroup" == */koompi-global-menu.service ]]
}

stop_processes() {
    local name pids waited
    for name in "$@"; do
        printf '%s     $ stop this session'"'"'s %s%s\n' "${C_DIM}" "$name" "${C_RST}"
        [[ "$DRY_RUN" == true ]] && continue
        pids="$(session_pids "$name")"
        [[ -n "$pids" ]] || continue
        # shellcheck disable=SC2086 # one pid per word
        kill $pids 2>/dev/null || true
        # like killall -w: wait until they are gone, at most 10 s
        for ((waited = 0; waited < 100; waited++)); do
            pids="$(for pid in $pids; do if kill -0 "$pid" 2>/dev/null; then echo "$pid"; fi; done)"
            [[ -z "$pids" ]] && break
            sleep 0.1
        done
        [[ -z "$pids" ]] || warn "could not stop $name"
    done
    return 0
}

count_shells() {
    local pid n=0
    while read -r pid; do
        [[ -n "$pid" ]] || continue
        if tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -qF -- '-c koompi'; then
            n=$((n + 1))
        fi
    done < <(session_pids qs)
    printf '%s\n' "$n"
}

LOCK_FILE="${TMPDIR:-/tmp}/koompi-update-$(id -u).lock"
[[ -d "${XDG_RUNTIME_DIR:-}" && -w "${XDG_RUNTIME_DIR:-}" ]] && LOCK_FILE="$XDG_RUNTIME_DIR/koompi-update.lock"

# flock(1) not a bash fd: a bash fd leaks into the restarted qs and holds the lock till logout; -o closes it pre-exec
run_locked() {
    have flock || die "flock (util-linux) is required"
    KOOMPI_UPDATE_LOCKED=1 flock -n -E 75 -o "$LOCK_FILE" "$BASH" "$0" "$@"
    local rc=$?
    (( rc == 75 )) || exit "$rc"
    local pid; pid="$(tr -dc '0-9' < "$LOCK_FILE" 2>/dev/null | head -c 20)"
    die "another koompi update is running (pid ${pid:-unknown})"
}

# same classes as services/Idle.qml: logind weighs the lid against handle-lid-switch alone; tail --pid self-ends if this run dies
INHIBIT_PID=""
stay_awake() {
    local -a cmd=(systemd-inhibit --what=sleep:idle:handle-lid-switch --mode=block --who=koompi-update --why='KOOMPI update in progress')
    have systemd-inhibit || { warn "systemd-inhibit not found; the machine may sleep or suspend during the upgrade"; return 0; }
    printf '%s     $ %s%s\n' "${C_DIM}" "${cmd[*]} tail --pid=$$ -f /dev/null" "${C_RST}"
    [[ "$DRY_RUN" == true ]] && return 0
    "${cmd[@]}" tail --pid=$$ -f /dev/null </dev/null >/dev/null 2>&1 &
    INHIBIT_PID=$!
    trap 'kill "$INHIBIT_PID" 2>/dev/null' EXIT
}

# 2 GiB not omarchy's 10: 64 GB eMMC school laptops; covers the download, pacman CheckSpace covers the install
require_free_space() {
    local path="$1" need_gib=2 avail_kib avail_gib
    avail_kib="$(df -Pk -- "$path" 2>/dev/null | awk 'NR == 2 { print $4 }')"
    [[ "$avail_kib" =~ ^[0-9]+$ ]] || die "cannot read the free space on $path (df failed)"
    avail_gib="$(awk -v k="$avail_kib" 'BEGIN { printf "%.1f", k / 1048576 }')"
    (( avail_kib >= need_gib * 1048576 )) \
        || die "only ${avail_gib} GiB free on $path; koompi update needs ${need_gib} GiB. Free some space and run it again"
    info "free space on $path: ${avail_gib} GiB (needs ${need_gib} GiB)"
}

# no qs ipc target for screenLocked; the shell mirrors it to logind LockedHint
# (modules/common/panels/lock/LockScreen.qml setLockedHint), readable from ssh; hyprlock sets none
session_locked() {
    local id
    while read -r id _; do
        [[ "$(loginctl show-session "$id" -p LockedHint --value 2>/dev/null)" == yes ]] && return 0
    done < <(loginctl list-sessions --no-legend 2>/dev/null | awk -v uid="$(id -u)" '$2 == uid { print $1 }')
    pgrep -x hyprlock >/dev/null 2>&1
}

# The lock screen is the shell: stopping qs under a lock leaves the seat on Hyprland's
# "lockscreen app died" screen. A locked session gets the restart after the unlock
# instead - the shell's lock (modules/koompi/lock/Lock.qml) runs it when it sees this marker.
defer_shell_restart() {
    [[ "${DRY_RUN:-false}" == true ]] && { info "would restart the shell after the unlock"; return 0; }
    mkdir -p "${XDG_RUNTIME_DIR:-/tmp}/koompi" && : > "${XDG_RUNTIME_DIR:-/tmp}/koompi/shell-restart-pending"
    warn "the session is locked; the shell restarts itself when you unlock"
}

# start_shell.sh gives the shell a unit of its own under session.slice, never this process's cgroup (a terminal's,
# which an OOM kill takes down whole), and pins it to wayland: an older session still exports xcb, and a shell on
# xcb maps no layer surfaces. A config without the script gets the shell started here, as before.
start_shell() {
    local start="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland/scripts/start_shell.sh"
    if [[ -x "$start" ]]; then
        ( setsid "$start" >/dev/null 2>&1 & )
        return 0
    fi
    warn "$start is missing; the shell starts inside this command's cgroup"
    ( setsid env QT_QPA_PLATFORM=wayland qs -c koompi >/dev/null 2>&1 & )
}

REBOOT_REASON=""
check_restart_needed() {
    local running newest dir pid
    running="$(uname -r)"
    # KOOMPI_UPDATE_MODULES_DIR: test hook (tests/test_update_guards.sh)
    newest="$(for dir in "${KOOMPI_UPDATE_MODULES_DIR:-/usr/lib/modules}"/*/; do
                  [[ -f "$dir/vmlinuz" ]] && basename "$dir"; done | sort -V | tail -1)"
    [[ -n "$newest" && "$newest" != "$running" ]] \
        && REBOOT_REASON="kernel $newest is installed but $running is running"
    pid="$(pidof -s Hyprland 2>/dev/null)" || return 0
    [[ "$(readlink "/proc/$pid/exe" 2>/dev/null)" == *' (deleted)' ]] \
        && REBOOT_REASON="${REBOOT_REASON:+$REBOOT_REASON; }the Hyprland binary was replaced under the running compositor"
    return 0
}

# ---------------------------------------------------------------------------
# J30: the transcript (audit O28) and firmware advice (O31).
# ---------------------------------------------------------------------------

# Same directory koompi-health appends to; koompi doctor --last-update reads it.
LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/koompi/logs"
TRANSCRIPT_KEEP=10

# Delete all but the newest $1 transcripts. The names carry the timestamp, so
# the glob's sort order is the chronological one.
prune_transcripts() {
    local keep="$1" i
    local -a logs=("$LOG_DIR"/update-*.log)
    [[ -e "${logs[0]}" ]] || return 0
    for (( i = 0; i < ${#logs[@]} - keep; i++ )); do
        rm -f -- "${logs[i]}"
    done
}

# Re-run this script under script(1) so everything it prints, pass or fail,
# lands in a file someone can be asked for. The inner run sees
# KOOMPI_UPDATE_TRANSCRIPT and does not re-exec again; the outer appends the
# exit line and names the file last, whatever happened. Never returns.
transcript_reexec() {
    have script || die "script (util-linux) is required to keep the update transcript"
    mkdir -p -- "$LOG_DIR" || die "cannot create $LOG_DIR"
    local log
    log="$LOG_DIR/update-$(date +%Y%m%d-%H%M%S).log"
    while [[ -e "$log" ]]; do   # same second as the previous run: the name is the order
        sleep 1; log="$LOG_DIR/update-$(date +%Y%m%d-%H%M%S).log"
    done
    prune_transcripts "$((TRANSCRIPT_KEEP - 1))"
    # script gives the inner run a pty, so it would colour a piped stdout
    [[ -t 1 ]] || export NO_COLOR=1
    local cmd
    cmd="$(printf '%q ' "$BASH" "$0" "$@")"
    KOOMPI_UPDATE_TRANSCRIPT="$log" script -qefc "$cmd" "$log"
    local rc=$?
    printf 'koompi update: exit %s at %s\n' "$rc" "$(date '+%Y-%m-%d %H:%M:%S')" >> "$log"
    printf '%stranscript: %s%s\n' "${C_DIM}" "${log/#$HOME/\~}" "${C_RST}"
    exit "$rc"
}

# After a successful packaged upgrade: a read-only look for firmware.
# `refresh` alone touches the network, so offline it fails and that is fine;
# `get-updates` with the three --no-*-check flags asks nothing (fwupdmgr 2.1:
# without them it can prompt to upload reports, refresh 30-day-old metadata,
# or enable remotes) and exits 2 for "nothing to do".
firmware_advice() {
    have fwupdmgr || return 0
    if [[ "$DRY_RUN" == true ]]; then
        info "would check for firmware updates (fwupdmgr get-updates)"
        return 0
    fi
    fwupdmgr refresh >/dev/null 2>&1 || true
    local out rc
    out="$(fwupdmgr get-updates --no-unreported-check --no-metadata-check --no-remote-check 2>&1)"
    rc=$?
    case "$rc" in
        0) info "firmware updates are available; apply them with 'koompi update --firmware'" ;;
        2) info "firmware: up to date" ;;
        *) warn "fwupdmgr could not check for firmware updates (exit $rc): ${out##*$'\n'}" ;;
    esac
    return 0
}

# After a packaged upgrade: rerun the DMI-gated quirks (audit O08) so what a
# kernel or NetworkManager update undid comes back. Never fails the update.
apply_hardware_quirks() {
    local tool=/usr/lib/koompi/apply-hardware
    [[ -x "$tool" ]] || return 0
    if [[ "$DRY_RUN" == true ]]; then
        info "would rerun the hardware quirks (sudo $tool)"
        return 0
    fi
    run sudo "$tool" \
        || warn "a hardware quirk failed; see /var/log/koompi/hardware.log"
    return 0
}

refuse_git_route_if_locked() {
    session_locked && die "session is locked; the update rewrites the live shell tree. Unlock and run 'koompi update' again"
    info "session lock: unlocked (logind LockedHint)"
}

# the checkout ./setup update ran from, for its check after the reload
UPDATED_CHECKOUT=''
# main reloads, after the migrations, so ./setup update is told not to
setup_update() {
    UPDATED_CHECKOUT="$1"
    KOOMPI_SETUP_NO_RELOAD=1 "$1/setup" update "${@:2}" || die "./setup update failed"
}

# after the reload, so the check sees what the user will; on a fault the checkout goes back on its own
check_after_reload() {
    [[ "$1" == from-git && "$NO_RELOAD" != true && "$DRY_RUN" != true && -n "$UPDATED_CHECKOUT" ]] || return 0
    "$UPDATED_CHECKOUT/setup" update --post-check || die "the update did not start cleanly; see above"
}

# koompi update --back: the checkout's ./setup goes back, and refuses when no version is recorded as good
go_back_from_git() {
    local repo=''
    [[ -s "$REPO_PATH_FILE" ]] && repo="$(< "$REPO_PATH_FILE")"
    [[ -n "$repo" && -x "$repo/setup" ]] \
        || die "going back needs the checkout this desktop was installed from, and none is recorded"
    refuse_git_route_if_locked
    local -a args=(--back)
    [[ "$DRY_RUN"    == true ]] && args+=(--dry-run)
    [[ "$ASSUME_YES" == true ]] && args+=(--yes)
    "$repo/setup" update "${args[@]}"
}

# packaged route only (the git route copies the trees in ./setup update); main reloads, so the sync is told not to
sync_code_trees() {
    step "Syncing the shell and Hyprland trees"
    have koompi-migrate || die "koompi-migrate is not on PATH; the shell and Hyprland trees were not synced"
    if [[ "$DRY_RUN" == true ]]; then
        info "dry run: would copy the packaged shell and Hyprland trees into your home (koompi-migrate --apply)"
        return 0
    fi
    KOOMPI_MIGRATE_NO_RELOAD=1 run koompi-migrate --apply || die "koompi-migrate --apply failed"
}

# 1 on a failed migration or a missing koompi-migrate: main still reloads, since a migration is never load-bearing, then fails the update
run_migrations() {
    step "Running migrations"
    have koompi-migrate || { warn "koompi-migrate is not on PATH; the migrations were not run"; return 1; }
    if [[ "$DRY_RUN" == true ]]; then
        local pending
        pending="$(koompi-migrate --pending | paste -sd' ' -)" || pending=""
        if [[ -n "$pending" ]]; then info "dry run: would run: $pending"; else info "dry run: no migrations pending"; fi
        return 0
    fi
    run koompi-migrate run && return 0
    warn "a migration failed, and the ones after it are still pending; 'koompi-migrate run' retries them, and the login notice offers them again"
    return 1
}

# `koompi update --firmware`: fwupdmgr update, interactively, and nothing else.
cmd_firmware() {
    have fwupdmgr || die "fwupdmgr is not installed; it comes with the fwupd package: sudo pacman -S fwupd"
    step "Updating firmware"
    run fwupdmgr update
    local rc=$?
    (( rc == 2 )) && { ok "firmware: nothing to update"; return 0; }
    return "$rc"
}

# Every merge that changes a value writes a backup and nothing else removed
# them: one machine had 50 by 2026-12. Keep the newest few; the names sort by time.
# Only this engine's own stamped backups: a hand-named one (config.json.bak-star)
# sorts above every stamp, so a looser glob kept those and pruned the new backup.
CONFIG_BACKUPS_KEPT=5
prune_config_backups() {
    local file="$1" old d='[0-9]'
    local -a all=()
    mapfile -t all < <(compgen -G "${file}.bak-$d$d$d$d$d$d$d$d-$d$d$d$d$d$d" | sort -r)
    for old in "${all[@]:CONFIG_BACKUPS_KEPT}"; do
        rm -f -- "$old"
    done
}

# Three-way merge of config defaults over the user's config.
#
# For every leaf: user == old default and new default differs -> apply the new
# default; user != old default -> the user owns it, keep theirs; a leaf new in
# the defaults -> add it. Arrays are one leaf (Quickshell's JsonAdapter replaces
# lists wholesale, so element-wise merging would fight the shell). Values the
# user added that the defaults never had are kept. Nothing is deleted.
#
# A linked leaf means what another leaf, its switch, says it means. When the
# merge moves the switch to its new default, the linked leaf takes its new
# default too: the user's value of it was written for the switch's old meaning.
# shellcheck disable=SC2016  # $old/$new/$user are jq variables
readonly MERGE_JQ_PROGRAM='
def linked: [
  # the tray: on, the pin list named the apps kept off the bar; off, the apps on it
  { "switch": ["tray", "invertPinnedItems"], "leaf": ["tray", "pinnedItems"] }
];
def follow($old; $new; $user):
  reduce linked[] as $l (.;
    ($user | getpath($l.switch)) as $u
    | ($old | getpath($l.switch)) as $o
    | ($new | getpath($l.switch)) as $n
    | if ($u == null or $u == $o) and $o != null and $n != null and $o != $n
         and ($new | getpath($l.leaf)) != null
      then setpath($l.leaf; $new | getpath($l.leaf))
      else . end);
def merge3($old; $new; $user):
  if (($new | type) == "object") and (($old | type) == "object") and (($user | type) == "object")
  then reduce (($old | keys_unsorted) + ($new | keys_unsorted) + ($user | keys_unsorted) | unique[]) as $k
      ({};
        . + (
          if $new | has($k)
          then { ($k): merge3($old[$k]; $new[$k]; $user[$k]) }
          elif $user | has($k)
          then { ($k): $user[$k] }
          else {} end))
  elif $user == null then $new
  elif $user == $old then $new
  else $user
  end;
merge3($old[0]; $new[0]; $user[0]) | follow($old[0]; $new[0]; $user[0])
'
