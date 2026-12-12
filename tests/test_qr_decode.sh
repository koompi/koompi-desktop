#!/usr/bin/env bash
# scripts/images/read-qr.sh, the region selector's "Read QR code": a code it finds is copied with wl-copy --sensitive
# and named in a notice (a link's notice opens it on a click, nothing opens on its own, and a tag in the code is shown
# as text); none found is a notice and leaves the clipboard alone; the frozen shot is removed either way. zbarimg,
# magick, wl-copy and the notice sender are stubs that write down what they were asked. Then, in a nested Hyprland
# running execs.lua's own clipboard watches (tests/with-nested-hyprland.sh), the code the script copies is on the
# clipboard and never in cliphist's history, while the ordinary copies around it are.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/dots/.config/quickshell/koompi/scripts/images/read-qr.sh"
EXECS="$REPO_ROOT/dots/.config/hypr/hyprland/execs.lua"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
[[ -x $SCRIPT ]] || { echo "FAIL: $SCRIPT is missing or not executable" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# $1 the case's name, $2 the code the stub zbarimg finds, or "none"
make_case() {
    local dir="$WORK/$1" tool
    mkdir -p "$dir/bin"
    : > "$dir/asked"
    [[ $2 == none ]] || printf '%s\n' "$2" > "$dir/code"
    printf 'frozen shot\n' > "$dir/shot.png"
    for tool in magick wl-copy koompi-notify-send xdg-open; do
        printf '#!/usr/bin/env bash\n{ printf "%%s" %q; printf " %%q" "$@"; printf "\\n"; } >> %q\n' "$tool" "$dir/asked" > "$dir/bin/$tool"
    done
    printf '#!/usr/bin/env bash\ncat > %q\n' "$dir/copied" >> "$dir/bin/wl-copy"
    cat > "$dir/bin/zbarimg" << SH
#!/usr/bin/env bash
{ printf zbarimg; printf ' %q' "\$@"; printf '\n'; } >> "$dir/asked"
[[ -f "\${@: -1}" ]] || exit 2
[[ -f "$dir/code" ]] || exit 4
cat "$dir/code"
SH
    chmod +x "$dir/bin"/*
}

# $1 the case's name, $2 the crop
read_qr() {
    local dir="$WORK/$1"
    env -i HOME="$dir" PATH="$dir/bin:/usr/bin:/bin" bash "$SCRIPT" "$dir/shot.png" "$2" "QR code copied" "No QR code found" \
        > "$dir/out" 2>&1
}

# $1 the case's name, $2 the line asked must hold, $3 what it means
asked() { grep -qxF -- "$2" "$WORK/$1/asked" || bad "$1: $3: asked $(tr '\n' '|' < "$WORK/$1/asked")"; }

url='https://example.com/pay?id=7&amount=3'
make_case link "$url"
read_qr link 120x80+10+20
asked link "magick $(printf '%q ' "$WORK/link/shot.png" -crop 120x80+10+20 +repage "$WORK/link/shot.png" | sed 's/ $//')" "the shot was not cropped to the region"
asked link "wl-copy --sensitive" "the code was not copied as sensitive"
[[ $(cat "$WORK/link/copied" 2> /dev/null) == "$url" && $(wc -c < "$WORK/link/copied") == "${#url}" ]] \
    || bad "link: the clipboard got '$(cat "$WORK/link/copied" 2> /dev/null)', not the code alone"
asked link "koompi-notify-send $(printf '%q ' -a Shell "QR code copied" "$url" --exec xdg-open "$url" | sed 's/ $//')" \
    "the notice does not name the link or open it on a click"
grep -q '^xdg-open' "$WORK/link/asked" && bad "link: the link was opened without a click"
[[ -e $WORK/link/shot.png ]] && bad "link: the frozen shot was left behind"

text='<img src=http://example.com/t.png> WIFI:S:home;P:secret;;'
make_case text "$text"
read_qr text ""
grep -q '^magick' "$WORK/text/asked" && bad "text: an empty crop (a click) still cropped the shot"
asked text "wl-copy --sensitive" "the code was not copied as sensitive"
asked text "koompi-notify-send $(printf '%q ' -a Shell "QR code copied" "&lt;img src=http://example.com/t.png> WIFI:S:home;P:secret;;" | sed 's/ $//')" \
    "the notice does not show the code as text, or offers to open what is not a link"

make_case none none
read_qr none 50x50+0+0
asked none "koompi-notify-send $(printf '%q ' -a Shell "No QR code found" "" | sed 's/ $//')" "no notice that nothing was found"
grep -q '^wl-copy' "$WORK/none/asked" && bad "none: the clipboard was touched with nothing found"
[[ -e $WORK/none/shot.png ]] && bad "none: the frozen shot was left behind"

# the history half: execs.lua's own watches, a real wl-copy and cliphist, in a nested session
nested=""
for tool in Hyprland hyprctl kwin_wayland dbus-run-session wl-copy wl-paste cliphist; do
    command -v "$tool" > /dev/null 2>&1 || { nested="skip: $tool not installed, the history half not run"; break; }
done
if [[ -z $nested ]]; then
    make_case history 'WIFI:S:office;P:qr-secret-4471;;'
    rm "$WORK/history/bin/wl-copy"
    cat > "$WORK/session.sh" << 'SH'
#!/usr/bin/env bash
set -uo pipefail
mapfile -t watches < <(grep -oE 'hl\.exec_cmd\("wl-paste [^"]+"\)' "$EXECS" | sed -E 's/^hl\.exec_cmd\("(.*)"\)$/\1/')
for watch in "${watches[@]}"; do
    bash -c "$watch" >> "$CASE/watch.log" 2>&1 &
done
trap 'jobs -p | xargs -r kill 2> /dev/null' EXIT
sleep 1
printf 'ordinary-before' | wl-copy
sleep 0.8
PATH="$CASE/bin:$PATH" bash "$SCRIPT" "$CASE/shot.png" "" "QR code copied" "No QR code found" >> "$CASE/out" 2>&1
sleep 0.8
printf 'clipboard %s\n' "$(wl-paste --no-newline)" >> "$CASE/readings"
printf 'ordinary-after' | wl-copy
sleep 0.8
printf 'history %s\n' "$(cliphist list | cut -f2 | tr '\n' '|')" >> "$CASE/readings"
SH
    CASE="$WORK/history" EXECS="$EXECS" SCRIPT="$SCRIPT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$WORK/session.sh"
    rc=$?
    if (( rc == 77 )); then
        nested="skip: Hyprland or KWin missing, the history half not run"
    elif (( rc != 0 )); then
        bad "the nested session ended with $rc"
    else
        clipboard="$(sed -n 's/^clipboard //p' "$WORK/history/readings")"
        history="$(sed -n 's/^history //p' "$WORK/history/readings")"
        [[ $clipboard == 'WIFI:S:office;P:qr-secret-4471;;' ]] || bad "history: the clipboard held '$clipboard', not the code"
        [[ $history == *ordinary-before* && $history == *ordinary-after* ]] || bad "history: an ordinary copy was not stored: '$history'"
        [[ $history == *qr-secret-4471* ]] && bad "history: the code reached cliphist: '$history'"
        nested="in a nested session the code was on the clipboard and not in the history: $history"
    fi
fi

(( failed )) && exit 1
echo "ok   read-qr.sh: a code is copied sensitive and named in a notice (a link opens only on a click, a tag shows as text); none found is a notice and leaves the clipboard; $nested"
