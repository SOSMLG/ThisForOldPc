#!/usr/bin/env bash
# Read-only verifier for ThisForOldPc.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
STATUS=0
REPO_ONLY=0

usage() {
    cat <<'EOF'
usage: bash verify.sh [--repo-only]

options:
  --repo-only  check repository files only; skip deployed state and commands
  -h, --help   show this help
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --repo-only) REPO_ONLY=1 ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'verify.sh: unknown argument: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

report() {
    local level="$1" name="$2" message="$3"
    printf '[%s] %s: %s\n' "$level" "$name" "$message"
    [ "$level" = FAIL ] && STATUS=1
    return 0
}

check_file() {
    local level="$1" name="$2" path="$3"
    if [ -f "$path" ]; then
        report PASS "$name" "$path exists"
    else
        report "$level" "$name" "$path is missing"
    fi
}

check_command() {
    local level="$1" name="$2"
    if command -v "$name" >/dev/null 2>&1; then
        report PASS "$name" "found on PATH"
    else
        report "$level" "$name" "not found on PATH"
    fi
}

check_executable() {
    local name="$1" path="$2"
    if [ -x "$path" ]; then
        report PASS "$name" "$path is executable"
    else
        report FAIL "$name" "$path is missing or not executable"
    fi
}

check_stale_ref() {
    local name="$1" needle="$2"
    local file found=0
    shift 2
    for file in "$@"; do
        [ -f "$file" ] || continue
        if grep -F -i -q "$needle" "$file"; then
            found=1
        fi
    done
    if [ "$found" -eq 1 ]; then
        report FAIL "$name" "stale reference found: $needle"
    else
        report PASS "$name" "no stale reference: $needle"
    fi
}

SOURCE_FILES=(
    "install.sh"
    "verify.sh"
    "vendor/dwm-6.5/dwm.c"
    "vendor/dwm-6.5/drw.c"
    "vendor/dwm-6.5/Makefile"
    "vendor/dwm-6.5/LICENSE"
    "patches/status2d-barpadding-20241018.diff"
    "vendor/slstatus-1.1/slstatus.c"
    "vendor/slstatus-1.1/util.c"
    "vendor/slstatus-1.1/Makefile"
    "vendor/slstatus-1.1/LICENSE"
    "vendor/st-luke/st.c"
    "vendor/st-luke/x.c"
    "vendor/st-luke/hb.c"
    "vendor/st-luke/boxdraw.c"
    "vendor/st-luke/Makefile"
    "vendor/st-luke/config.mk"
    "vendor/st-luke/LICENSE"
    "configs/dwm/config.h"
    "configs/dwm/browser.sh"
    "configs/dwm/audio.sh"
    "configs/dwm/power.sh"
    "configs/dwm/term.sh"
    "configs/st/config.h"
    "configs/slstatus/config.h"
    "configs/wallpaper/darkmatter.png"
    "configs/xinit/xinitrc"
    "configs/xinit/session.sh"
    "test.sh"
    "configs/X11/Xresources"
    "configs/dunst/dunstrc"
    "configs/nvim/init.lua"
    "configs/bash/bashrc"
    "configs/gtk-3.0/settings.ini"
    "configs/gtk-3.0/gtk.css"
    "configs/picom/picom.conf"
    "configs/zathura/zathurarc"
    "configs/mpv/mpv.conf"
    "configs/cava/config"
    "configs/fastfetch/config.jsonc"
    "configs/zram/zram-generator.conf"
    "configs/firefox/user.js"
    "configs/firefox/chrome/userChrome.css"
    "configs/firefox/chrome/userContent.css"
    "configs/init/zramswap.openrc"
    "configs/init/zramswap.sysv"
    "configs/init/zramswap.default"
)

for rel in "${SOURCE_FILES[@]}"; do
    check_file FAIL "source $rel" "$SCRIPT_DIR/$rel"
done

for dir in configs/i3 configs/i3status configs/alacritty configs/thunar; do
    if [ -e "$SCRIPT_DIR/$dir" ]; then
        report FAIL "removed $dir" "directory still exists"
    else
        report PASS "removed $dir" "absent"
    fi
done

# One palette across every themed file. Catches a config that drifts back to an
# older shade and makes the desktop look patched together.
PALETTE_FILES=(
    "$SCRIPT_DIR/configs/dwm/config.h"
    "$SCRIPT_DIR/configs/slstatus/config.h"
    "$SCRIPT_DIR/configs/st/config.h"
    "$SCRIPT_DIR/configs/X11/Xresources"
    "$SCRIPT_DIR/configs/dunst/dunstrc"
    "$SCRIPT_DIR/configs/gtk-3.0/gtk.css"
    "$SCRIPT_DIR/configs/picom/picom.conf"
    "$SCRIPT_DIR/configs/zathura/zathurarc"
    "$SCRIPT_DIR/configs/mpv/mpv.conf"
    "$SCRIPT_DIR/configs/cava/config"
    "$SCRIPT_DIR/configs/fastfetch/config.jsonc"
    "$SCRIPT_DIR/configs/dwm/power.sh"
    "$SCRIPT_DIR/configs/firefox/chrome/userChrome.css"
    "$SCRIPT_DIR/configs/firefox/chrome/userContent.css"
)

for old in "#16181D" "#202329" "#30343B" "#D8D3C8" "#9A9AA2" "#C46B4E" "#E8A33D"; do
    check_stale_ref "old palette $old" "$old" "${PALETTE_FILES[@]}"
done

# The gaps live in the vendored dwm.c, not in a patch applied at build time,
# so a vendor update must keep both halves wired together.
if grep -q 'gappx' "$SCRIPT_DIR/configs/dwm/config.h" 2>/dev/null &&
   grep -q 'gappx' "$SCRIPT_DIR/vendor/dwm-6.5/dwm.c" 2>/dev/null; then
    report PASS "dwm gaps" "gappx wired into tile and monocle"
else
    report FAIL "dwm gaps" "gappx missing from config.h or dwm.c"
fi

# dunst 1.12 rejects keys outside a section, so the first line must open one.
if [ "$(head -n 1 "$SCRIPT_DIR/configs/dunst/dunstrc")" = "[global]" ]; then
    report PASS "dunst config" "[global] section present"
else
    report FAIL "dunst config" "configs/dunst/dunstrc must start with [global]"
fi

# dwm binds Return to the terminal, so zoom moved to super+Shift+z. A leftover
# MODKEY+Return zoom binding would silently never fire.
if grep -q 'XK_Return, *zoom' "$SCRIPT_DIR/configs/dwm/config.h" 2>/dev/null; then
    report FAIL "dwm keys" "MODKEY+Return is bound to zoom as well as the terminal"
else
    report PASS "dwm keys" "no duplicate MODKEY+Return binding"
fi

if [ "$REPO_ONLY" -eq 1 ]; then
    exit "$STATUS"
fi

REQUIRED_CONFIGS=(
    "dwm/browser.sh"
    "dwm/audio.sh"
    "wallpaper/darkmatter.png"
    "X11/Xresources"
    "dunst/dunstrc"
    "nvim/init.lua"
    "tfop/bashrc"
    "gtk-3.0/settings.ini"
    "gtk-3.0/gtk.css"
    "picom/picom.conf"
    "zathura/zathurarc"
    "mpv/mpv.conf"
    "cava/config"
    "fastfetch/config.jsonc"
    "dwm/power.sh"
)

for rel in "${REQUIRED_CONFIGS[@]}"; do
    check_file FAIL "deployed $rel" "$CONFIG_DIR/$rel"
done
check_file FAIL "deployed .xinitrc" "$HOME/.xinitrc"

if [ -f "$CONFIG_DIR/mimeapps.list" ] &&
   grep -q 'zathura.desktop' "$CONFIG_DIR/mimeapps.list" 2>/dev/null &&
   grep -q 'nsxiv.desktop' "$CONFIG_DIR/mimeapps.list" 2>/dev/null &&
   grep -q 'mpv.desktop' "$CONFIG_DIR/mimeapps.list" 2>/dev/null; then
    report PASS "default handlers" "pdf to zathura, images to nsxiv, media to mpv"
else
    report WARN "default handlers" "run install.sh to set the light viewers"
fi

if [ -f "$HOME/.xinitrc" ] && grep -q 'tfop-session' "$HOME/.xinitrc" 2>/dev/null; then
    report PASS "session wrapper" ".xinitrc starts tfop-session inside the dbus session"
else
    report WARN "session wrapper" "rerun install.sh to deploy the session wrapper"
fi

if [ -f "$HOME/.bashrc" ] && grep -q 'tfop/bashrc' "$HOME/.bashrc" 2>/dev/null; then
    report PASS "bashrc hook" "$HOME/.bashrc sources tfop/bashrc"
else
    report WARN "bashrc hook" "run install.sh to add the guarded source line"
fi

# A prompt written with doubled escapes prints \[ and \e literally, and a bad
# shopt name aborts the file halfway. Both are cheap to catch here.
if command -v bash >/dev/null 2>&1; then
    if bash -n "$SCRIPT_DIR/configs/bash/bashrc" 2>/dev/null; then
        report PASS "bashrc syntax" "bash -n clean"
    else
        report FAIL "bashrc syntax" "bash -n failed"
    fi
    if grep -F '\\[' "$SCRIPT_DIR/configs/bash/bashrc" >/dev/null 2>&1; then
        report FAIL "bashrc prompt" "doubled prompt escape in configs/bash/bashrc"
    else
        report PASS "bashrc prompt" "prompt escapes are single"
    fi
fi

for legacy in "$CONFIG_DIR/i3" "$CONFIG_DIR/i3status"; do
    if [ -e "$legacy" ]; then
        report WARN "legacy $legacy" "still present; run install.sh to move it aside"
    else
        report PASS "legacy $legacy" "absent"
    fi
done

if command -v i3 >/dev/null 2>&1; then
    report WARN "legacy i3 binary" "$(command -v i3) is still installed; install.sh removes it"
else
    report PASS "legacy i3 binary" "not installed"
fi
check_executable "deployed dwm/browser.sh" "$CONFIG_DIR/dwm/browser.sh"
check_executable "deployed dwm/audio.sh" "$CONFIG_DIR/dwm/audio.sh"
check_executable "deployed dwm/power.sh" "$CONFIG_DIR/dwm/power.sh"
check_executable "deployed .xinitrc" "$HOME/.xinitrc"
check_executable "installed dwm" "/usr/local/bin/dwm"
check_executable "installed slstatus" "/usr/local/bin/slstatus"
check_executable "installed tfop-term" "/usr/local/bin/tfop-term"
check_executable "installed tfop-session" "/usr/local/bin/tfop-session"

for cmd in dmenu feh nvim xinit xrdb xsetroot xclip w3m pcmanfm; do
    check_command FAIL "$cmd" "$cmd"
done

terminal=""
for cmd in st stterm xterm; do
    if command -v "$cmd" >/dev/null 2>&1; then
        terminal="$cmd"
        break
    fi
done
if [ -n "$terminal" ]; then
    report PASS terminal "using $terminal"
else
    report FAIL terminal "no terminal found (need st, stterm, or xterm)"
fi

for cmd in brightnessctl scrot dunst lxpolkit udisksctl rfkill mupdf tlp zramctl; do
    check_command WARN "$cmd" "$cmd"
done

if command -v firefox >/dev/null 2>&1 || command -v firefox-esr >/dev/null 2>&1; then
    report PASS browser "firefox or firefox-esr found"
else
    report WARN browser "no firefox found; w3m is the fallback"
fi

ff_profiles=0
ff_themed=0
if [ -d "$HOME/.mozilla/firefox" ]; then
    for profile in "$HOME"/.mozilla/firefox/*/; do
        { [ -f "$profile/prefs.js" ] || [ -f "$profile/user.js" ]; } || continue
        ff_profiles=$((ff_profiles + 1))
        if [ -f "$profile/user.js" ] && [ -f "$profile/chrome/userChrome.css" ]; then
            ff_themed=$((ff_themed + 1))
        fi
    done
fi
if [ "$ff_profiles" -eq 0 ]; then
    report WARN "firefox theme" "no profile yet; start Firefox once, then rerun install.sh"
elif [ "$ff_themed" -eq "$ff_profiles" ]; then
    report PASS "firefox theme" "$ff_themed profile(s) themed"
else
    report WARN "firefox theme" "$ff_themed of $ff_profiles profiles themed; rerun install.sh"
fi

xlibre_present=0
command -v Xlibre >/dev/null 2>&1 && xlibre_present=1
if command -v dpkg-query >/dev/null 2>&1; then
    dpkg-query -W -f='${Status}\n' xlibre 2>/dev/null | grep -q 'install ok installed' && xlibre_present=1
fi
if command -v pacman >/dev/null 2>&1; then
    pacman -Q xlibre-meta >/dev/null 2>&1 && xlibre_present=1
    pacman -Q xlibre-xserver >/dev/null 2>&1 && xlibre_present=1
fi
if [ "$xlibre_present" -eq 1 ]; then
    report PASS "X server" "XLibre"
elif command -v Xorg >/dev/null 2>&1; then
    report PASS "X server" "Xorg"
else
    report WARN "X server" "neither XLibre nor Xorg on PATH"
fi

# A greeter or remote session server starts the X server itself. If XLibre
# cannot start there, the machine sits at a failed login; Xorg is the safe
# choice for that setup.
if [ "$xlibre_present" -eq 1 ] &&
   { command -v lightdm >/dev/null 2>&1 ||
     command -v gdm3 >/dev/null 2>&1 ||
     command -v sddm >/dev/null 2>&1 ||
     command -v lxdm >/dev/null 2>&1 ||
     command -v xdm >/dev/null 2>&1 ||
     dpkg-query -W -f='${Status}' xrdp 2>/dev/null | grep -q 'install ok installed' ||
     dpkg-query -W -f='${Status}' x2goserver 2>/dev/null | grep -q 'install ok installed'; }; then
    report WARN "display manager" "auto installs XLibre; use --xorg if the greeter or xrdp cannot start"
fi

# Sources are a hint, not a requirement: XLibre on Arch comes from a binary
# repo, and a hand-installed XLibre needs no extra source at all.
if command -v apt-get >/dev/null 2>&1; then
    xlibre_repo=0
    for src in /etc/apt/sources.list /etc/apt/sources.list.d/*.list \
               /etc/apt/sources.list.d/*.sources; do
        [ -f "$src" ] || continue
        if grep -qs xlibre "$src"; then
            xlibre_repo=1
            break
        fi
    done
    if [ "$xlibre_repo" -eq 1 ]; then
        report PASS "XLibre repo" "configured in /etc/apt"
    elif [ "$xlibre_present" -eq 1 ]; then
        report PASS "XLibre repo" "not needed; XLibre is already installed"
    else
        report WARN "XLibre repo" "not configured; auto mode uses Xorg"
    fi
    if [ -f /etc/apt/preferences.d/tfop-backports.pref ]; then
        report PASS backports "neovim/firefox-esr pinned to the release backports"
    else
        report WARN backports "/etc/apt/preferences.d/tfop-backports.pref is missing"
    fi
fi

if [ -d /run/systemd/system ]; then
    report PASS init "systemd"
elif command -v rc-update >/dev/null 2>&1 && [ -d /etc/runlevels ]; then
    report PASS init "OpenRC"
elif command -v update-rc.d >/dev/null 2>&1; then
    report PASS init "sysvinit"
else
    report WARN init "unknown init system"
fi

if [ -d /sys/block/zram0 ]; then
    report PASS zram "/sys/block/zram0 exists"
elif [ -r /etc/systemd/zram-generator.conf.d/tfop.conf ] ||
     [ -r /etc/default/zramswap ] ||
     [ -r /etc/zramswap.conf ]; then
    report WARN zram "configured but not active yet; reboot may be required"
else
    report WARN zram "not configured on this host"
fi

STALE_FILES=(
    "$CONFIG_DIR/gtk-3.0/settings.ini"
    "$SCRIPT_DIR/configs/dwm/config.h"
    "$SCRIPT_DIR/configs/st/config.h"
    "$SCRIPT_DIR/configs/slstatus/config.h"
)

for stale in picom alacritty thunar papirus JetBrainsMono "tray_output primary" "i3status" "bindsym" "dwm-titus"; do
    check_stale_ref "stale $stale" "$stale" "${STALE_FILES[@]}"
done

exit "$STATUS"
