#!/usr/bin/env bash
# One-shot tester for ThisForOldPc.
#
# Runs the read-only verifier, a few runtime probes that need the installed
# desktop, writes a report and prints the manual checklist that no script can
# check for you. Run it on the target machine after install.sh.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
REPO_ONLY=0
LOG=""

usage() {
    cat <<'EOF'
usage: bash test.sh [--repo-only] [--log FILE]

options:
  --repo-only  repository files only; skip deployed checks and runtime probes
  --log FILE   write the report to FILE (default: tfop-report-<date>.txt)
  -h, --help   show this help

The exit code is 0 only when the verifier passes and no FAIL line is found.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --repo-only) REPO_ONLY=1 ;;
        --log)
            shift
            if [ "$#" -eq 0 ] || [ -z "$1" ]; then
                printf 'test.sh: --log needs a path\n' >&2
                exit 2
            fi
            LOG="$1"
            ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'test.sh: unknown argument: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

[ -n "$LOG" ] || LOG="$PWD/tfop-report-$(date +%Y%m%d-%H%M%S).txt"
: > "$LOG" || { printf 'test.sh: cannot write %s\n' "$LOG" >&2; exit 2; }

say() {
    printf '%s\n' "$*"
    printf '%s\n' "$*" >> "$LOG"
}

os_name() {
    if [ -r /etc/os-release ]; then
        ( . /etc/os-release; printf '%s' "${PRETTY_NAME:-unknown}" )
    else
        printf 'unknown'
    fi
}

init_name() {
    ps -p 1 -o comm= 2>/dev/null | tr -d ' ' || printf 'unknown'
}

xserver_name() {
    if command -v Xlibre >/dev/null 2>&1; then
        printf 'XLibre'
    elif command -v dpkg-query >/dev/null 2>&1 &&
         dpkg-query -W -f='${Status}' xlibre 2>/dev/null | grep -q 'install ok installed'; then
        printf 'XLibre (package)'
    elif command -v Xorg >/dev/null 2>&1; then
        printf 'Xorg'
    else
        printf 'not found'
    fi
}

run_probe() {
    local name="$1" cmd=()
    shift
    if ! command -v "$1" >/dev/null 2>&1; then
        say "[SKIP] runtime $name: not installed"
        return 0
    fi
    cmd=("$@")
    if command -v timeout >/dev/null 2>&1; then
        cmd=(timeout 30 "${cmd[@]}")
    fi
    if "${cmd[@]}" >/dev/null 2>&1; then
        say "[PASS] runtime $name"
    else
        say "[WARN] runtime $name: exited nonzero"
    fi
}

say "ThisForOldPc test report"
say "date:   $(date '+%Y-%m-%d %H:%M:%S')"
say "host:   $(uname -n)"
say "distro: $(os_name)"
say "kernel: $(uname -r)"
say "init:   $(init_name)"
say "x:      $(xserver_name)"
say "display: ${DISPLAY:-none}"
say "repo:   $SCRIPT_DIR"
say "report: $LOG"

say ""
say "== verifier =="
if [ "$REPO_ONLY" -eq 1 ]; then
    bash "$SCRIPT_DIR/verify.sh" --repo-only 2>&1 | tee -a "$LOG"
else
    bash "$SCRIPT_DIR/verify.sh" 2>&1 | tee -a "$LOG"
fi
VERIFY_RC=${PIPESTATUS[0]}

PASSES=$(grep -c '^\[PASS\]' "$LOG" 2>/dev/null || true)
FAILS=$(grep -c '^\[FAIL\]' "$LOG" 2>/dev/null || true)
WARNS=$(grep -c '^\[WARN\]' "$LOG" 2>/dev/null || true)

if [ "$REPO_ONLY" -eq 0 ]; then
    say ""
    say "== runtime probes =="
    run_probe "nvim headless" nvim --headless +qa
    run_probe "dunst" dunst --version
    run_probe "cava" cava -v
    run_probe "mpv" mpv --version
    run_probe "zathura" zathura --version
    run_probe "picom" picom --version
    run_probe "fastfetch" fastfetch --config "$CONFIG_DIR/fastfetch/config.jsonc"

    if command -v xdg-mime >/dev/null 2>&1; then
        pdf_handler="$(xdg-mime query default application/pdf 2>/dev/null || true)"
        case "$pdf_handler" in
            *zathura*) say "[PASS] default pdf handler: $pdf_handler" ;;
            *) say "[WARN] default pdf handler: ${pdf_handler:-none}" ;;
        esac
    fi
fi

say ""
say "== manual checks (real X session) =="
say "  1. startx, then the bar shows battery, RAM, CPU, disk, Wi-Fi and clock."
say "  2. super+p opens dmenu; super+Return opens the terminal."
say "  3. windows keep 8 px gaps and a 2 px border; the bar floats 6 px down."
say "  4. notify-send test shows a dark notification with a red frame."
say "  5. super+Shift+p opens a PDF, super+Shift+v cava, super+Shift+i fastfetch."
say "  6. super+Shift+x offers lock, suspend, reboot, shutdown and logout."
say "  7. volume and brightness keys change the level."
say "  8. Firefox, zathura and mpv all follow the dark red palette."

say ""
if [ "$VERIFY_RC" -eq 0 ] && [ "${FAILS:-0}" -eq 0 ]; then
    say "RESULT: PASS  ($PASSES passed, $WARNS warnings)"
    exit 0
fi

say "RESULT: FAIL  ($PASSES passed, $FAILS failed, $WARNS warnings)"
exit 1
