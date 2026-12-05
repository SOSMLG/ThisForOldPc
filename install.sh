#!/usr/bin/env bash
# Lightweight dwm (X11) setup for old and modern hardware.
# One fixed profile. Run from anywhere as a normal user.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="/usr/local/bin"
APT_UPDATED=0
APT_REPO_CHANGED=0
XLIBRE_REPO_OK=0
DRY_RUN=0
ZRAM_CONFIG="$SCRIPT_DIR/configs/zram/zram-generator.conf"
ZRAM_DROPIN="/etc/systemd/zram-generator.conf.d/tfop.conf"

log() { printf '[thisforoldpc] %s\n' "$*"; }
fail() { printf '[thisforoldpc] FAIL: %s\n' "$*" >&2; exit 1; }

XSERVER_PREF="${TFOP_XSERVER:-auto}"
OFFICE_MODE="${TFOP_OFFICE:-light}"
COMPOSITOR_MODE="${TFOP_COMPOSITOR:-auto}"

usage() {
    cat <<'EOF'
usage: bash install.sh [--dry-run] [--xlibre|--xorg]

options:
  --dry-run   print package and config actions without changing the system
  --xlibre    use XLibre when its packages are available
  --xorg      force the Xorg server
  -h, --help  show this help

environment:
  TFOP_XSERVER=auto|xlibre|xorg   X server preference (default auto)
  TFOP_BACKPORTS=0                keep the release backports out of apt
  TFOP_OFFICE=light|full|none     abiword+gnumeric, libreoffice, or nothing
  TFOP_COMPOSITOR=auto|picom|none shadows and fading, or a bare session
  TFOP_PRIV=sudo|doas             privilege helper
  TFOP_SKIP_APT_UPDATE=1          skip apt-get update
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --xlibre) XSERVER_PREF=xlibre ;;
        --xorg) XSERVER_PREF=xorg ;;
        -h|--help) usage; exit 0 ;;
        *) fail "unknown argument: $1" ;;
    esac
    shift
done

case "$XSERVER_PREF" in
    auto|xlibre|xorg) ;;
    *) fail "TFOP_XSERVER must be auto, xlibre or xorg" ;;
esac

case "$OFFICE_MODE" in
    light|full|none) ;;
    *) fail "TFOP_OFFICE must be light, full or none" ;;
esac

case "$COMPOSITOR_MODE" in
    auto|picom|none) ;;
    *) fail "TFOP_COMPOSITOR must be auto, picom or none" ;;
esac

command_exists() { command -v "$1" >/dev/null 2>&1; }

priv() {
    if [ -n "${TFOP_PRIV:-}" ]; then
        command_exists "$TFOP_PRIV" || fail "TFOP_PRIV=$TFOP_PRIV is not installed"
        "$TFOP_PRIV" "$@"
    elif command_exists sudo; then
        sudo "$@"
    elif command_exists doas; then
        doas "$@"
    else
        fail "no privilege helper found (sudo or doas)"
    fi
}

detect_pkg() {
    if command_exists apt; then echo apt
    elif command_exists dnf; then echo dnf
    elif command_exists pacman; then echo pacman
    elif command_exists zypper; then echo zypper
    else echo unknown; fi
}

# systemd is left completely alone. OpenRC and sysvinit get their own service
# handling for zram and the session helpers; anything else is treated as
# manual. This is what makes Devuan, Artix/OpenRC and Alpine-style setups work.
detect_init() {
    local pid1
    pid1="$(ps -p 1 -o comm= 2>/dev/null | tr -d ' ')"
    if [ "$pid1" = systemd ]; then echo systemd
    elif command_exists rc-update && [ -d /etc/runlevels ]; then echo openrc
    elif command_exists update-rc.d; then echo sysvinit
    elif command_exists runit; then echo runit
    else echo unknown; fi
}

PKG="$(detect_pkg)"
INIT_SYSTEM="$(detect_init)"
[ "$PKG" = unknown ] && fail "unsupported distro (need apt, dnf, pacman or zypper)"
[ "$(id -u)" -eq 0 ] && fail "run as a normal user, not root"

apt_update_once() {
    [ "$APT_UPDATED" -eq 1 ] && return 0
    [ "${TFOP_SKIP_APT_UPDATE:-0}" = 1 ] && return 0
    priv apt-get update || return 1
    APT_UPDATED=1
}

pkg_installed() {
    case "$PKG" in
        # dpkg -s also succeeds for a package in the config-files (rc) state,
        # which is exactly what a removed Xorg looks like after XLibre. Ask
        # dpkg-query for the status string instead.
        apt) dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed' ;;
        dnf|zypper) rpm -q "$1" >/dev/null 2>&1 ;;
        pacman) pacman -Q "$1" >/dev/null 2>&1 ;;
    esac
}

pkg_available() {
    local cand
    case "$PKG" in
        apt)
            # A package can be listed in the index with no install candidate,
            # for example firmware when the non-free component is disabled.
            # One such name makes apt refuse the whole transaction, so require
            # a real candidate instead of trusting the index entry.
            cand="$(apt-cache policy "$1" 2>/dev/null | sed -n 's/^ *Candidate: //p' | head -n 1)"
            if [ -n "$cand" ] && [ "$cand" != "(none)" ]; then
                return 0
            fi
            if [ -n "$cand" ] || apt-cache show "$1" >/dev/null 2>&1; then
                # Known name without a direct candidate, for example the dmenu
                # virtual package on Debian. Let apt resolve the provider.
                apt-get install -s -y "$1" >/dev/null 2>&1 && return 0
                return 1
            fi
            # No metadata for this name at all. Dry-run cannot refresh apt
            # lists, so it treats unknown names as candidates.
            [ "$DRY_RUN" -eq 1 ] && return 0
            return 1
            ;;
        dnf) [ -n "$(dnf repoquery --quiet "$1" 2>/dev/null)" ] ;;
        pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
        zypper) zypper --non-interactive info "$1" >/dev/null 2>&1 ;;
    esac
}

resolve_pkg() {
    local candidate
    for candidate in "$@"; do
        if pkg_installed "$candidate" || pkg_available "$candidate"; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

CORE_PACKAGES=()
OPTIONAL_PACKAGES=()

append_core() {
    local pkg="$1"
    case " ${CORE_PACKAGES[*]:-} " in
        *" $pkg "*) return 0 ;;
        *) CORE_PACKAGES+=("$pkg") ;;
    esac
}

append_optional() {
    local pkg="$1"
    case " ${OPTIONAL_PACKAGES[*]:-} " in
        *" $pkg "*) return 0 ;;
        *) OPTIONAL_PACKAGES+=("$pkg") ;;
    esac
}

add_core() {
    local label="$1" pkg
    shift
    pkg="$(resolve_pkg "$@")" || fail "no package found for $label"
    append_core "$pkg"
}

add_optional() {
    local label="$1" pkg
    shift
    if pkg="$(resolve_pkg "$@")"; then
        append_optional "$pkg"
    else
        log "skip $label: no package candidate on this release"
    fi
}

# Daily-use apps. These are what turn the window manager into a desktop: read
# a PDF, look at a photo, play a video, unpack an archive, open a document.
# Everything here is optional so a minimal install still succeeds.
setup_daily_apps() {
    local pkg

    add_optional "pdf viewer" zathura
    if pkg="$(resolve_pkg zathura-pdf-poppler zathura-pdf-mupdf)"; then
        append_optional "$pkg"
    else
        log "skip pdf backend: no zathura backend on this release"
    fi
    add_optional "image viewer" nsxiv
    add_optional "media player" mpv
    add_optional "audio visualiser" cava
    add_optional "system info" fastfetch
    add_optional "archive tools" p7zip-full unzip zip
    add_optional "document fonts" fonts-liberation fonts-dejavu-core
    add_optional "terminal mixer" pulsemixer
    add_optional "volume control" pavucontrol
    # A mixer needs a sound server. PipeWire is left to the distro when it is
    # already there; otherwise PulseAudio gives pactl, pavucontrol and Firefox
    # a working sink on a minimal install.
    if [ "$PKG" = apt ] && ! pkg_installed pipewire && ! pkg_installed pipewire-pulse; then
        add_optional "sound server" pulseaudio pulseaudio-utils
    fi
    add_optional "network editor" nm-connection-editor
    add_optional "bluetooth" bluez
    add_optional "printing" cups

    case "$OFFICE_MODE" in
        light)
            # AbiWord and Gnumeric open .doc and .xls without the LibreOffice
            # footprint, which is the difference between usable and painful on
            # a 2 GB machine.
            add_optional "word processor" abiword
            add_optional "spreadsheet" gnumeric
            ;;
        full)
            # Writer and Calc only: Impress, Base and Math are the heavy part
            # of the suite and are not needed to read a document.
            add_optional "word processor" libreoffice-writer
            add_optional "spreadsheet" libreoffice-calc
            add_optional "office theme" libreoffice-gtk3
            ;;
        none)
            log "office: skipped (TFOP_OFFICE=none)"
            ;;
    esac
}

# Point the desktop at the light viewers. xdg-mime writes ~/.config/mimeapps.list,
# so a later choice in the file manager still wins.
set_default_apps() {
    local mime set=""

    command_exists xdg-mime || return 0

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would set zathura, nsxiv and mpv as default handlers"
        return 0
    fi

    if [ -f /usr/share/applications/org.pwmt.zathura.desktop ]; then
        for mime in application/pdf application/epub+zip; do
            xdg-mime default org.pwmt.zathura.desktop "$mime" 2>/dev/null || true
        done
        set="$set pdf=zathura"
    fi
    if [ -f /usr/share/applications/nsxiv.desktop ]; then
        for mime in image/png image/jpeg image/gif image/webp image/bmp; do
            xdg-mime default nsxiv.desktop "$mime" 2>/dev/null || true
        done
        set="$set images=nsxiv"
    fi
    if [ -f /usr/share/applications/mpv.desktop ]; then
        for mime in video/mp4 video/x-matroska audio/mpeg audio/flac; do
            xdg-mime default mpv.desktop "$mime" 2>/dev/null || true
        done
        set="$set media=mpv"
    fi
    if [ -n "$set" ]; then
        log "default apps:$set"
    else
        log "default apps: no viewer desktop files found; left unchanged"
    fi
}

install_packages() {
    local label="$1" pkg missing=() rc=0
    shift
    for pkg in "$@"; do
        pkg_installed "$pkg" || missing+=("$pkg")
    done
    if [ "${#missing[@]}" -eq 0 ]; then
        log "$label: all packages already installed"
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install $label: ${missing[*]}"
        return 0
    fi
    case "$PKG" in
        apt)
            if ! apt_update_once; then rc=1; fi
            if [ "$rc" -eq 0 ] &&
               ! priv apt-get install -y --no-install-recommends "${missing[@]}"; then
                rc=1
            fi
            ;;
        dnf)
            if ! priv dnf install -y --setopt=install_weak_deps=False "${missing[@]}"; then
                rc=1
            fi
            ;;
        pacman)
            if ! priv pacman -S --needed --noconfirm "${missing[@]}"; then
                rc=1
            fi
            ;;
        zypper)
            if ! priv zypper --non-interactive install --no-recommends "${missing[@]}"; then
                rc=1
            fi
            ;;
    esac
    if [ "$rc" -ne 0 ]; then
        if [ "$label" = optional ]; then
            log "optional packages failed; continuing"
            return 0
        fi
        fail "$label package install failed"
    fi
    log "$label: installed ${missing[*]}"
}

install_file_to() {
    local src_rel="$1" dst="$2" mode="${3:-644}"
    local src="$SCRIPT_DIR/$src_rel" bak

    [ -f "$src" ] || fail "missing payload: $src"

    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        # Content is identical; still keep the mode in step with the payload.
        if [ "$DRY_RUN" -eq 0 ]; then
            chmod "$mode" "$dst" 2>/dev/null || true
        fi
        log "unchanged $dst"
        return 0
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install $src_rel to $dst"
        return 0
    fi

    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        bak="${dst}.bak.$(date +%Y%m%d-%H%M%S).$$"
        cp -a "$dst" "$bak"
        log "backed up $dst to $bak"
        if [ -L "$dst" ]; then
            rm -f "$dst"
        fi
    fi

    cp "$src" "$dst"
    chmod "$mode" "$dst"
    log "installed $dst"
}

install_file() {
    install_file_to "$1" "$CONFIG_DIR/$2" "${3:-}"
}

# install_file_to resolves its source against the repo root. Profile files live
# under $HOME, so their source is already absolute; this variant keeps it so.
install_abs_to() {
    local src="$1" dst="$2" mode="${3:-644}" bak

    [ -f "$src" ] || fail "missing payload: $src"

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install $src to $dst"
        return 0
    fi

    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        log "unchanged $dst"
        return 0
    fi

    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        bak="${dst}.bak.$(date +%Y%m%d-%H%M%S).$$"
        cp -a "$dst" "$bak"
        log "backed up $dst to $bak"
        if [ -L "$dst" ]; then
            rm -f "$dst"
        fi
    fi

    cp "$src" "$dst"
    chmod "$mode" "$dst"
    log "installed $dst"
}

# The bash setup is sourced, not replaced. Add one guarded line to ~/.bashrc
# so a rerun, or a user's own bashrc edits, are never overwritten.
hook_bashrc() {
    local rc="$HOME/.bashrc" hook="$CONFIG_DIR/tfop/bashrc" bak

    if [ -f "$rc" ] && grep -q 'tfop/bashrc' "$rc" 2>/dev/null; then
        log "unchanged $rc hook"
        return 0
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would add a guarded source line for $hook to $rc"
        return 0
    fi

    touch "$rc"
    bak="$rc.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a "$rc" "$bak"
    {
        printf '\n# ThisForOldPc bash setup, added by install.sh\n'
        # Absolute path: XDG_CONFIG_HOME may move the payload away from
        # ~/.config, and the hook must still point at the installed file.
        printf '[ -f "%s" ] && . "%s"\n' "$hook" "$hook"
    } >> "$rc"
    log "added tfop hook to $rc (backup $bak)"
}

# Install a built binary or system script into BIN_DIR. Backs up an existing
# file first, like install_file_to does for configs.
install_bin() {
    local src_rel="$1" dst="$2"
    local src="$SCRIPT_DIR/$src_rel" bak

    [ -f "$src" ] || fail "missing payload: $src"

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install $src_rel to $dst"
        return 0
    fi
    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        log "unchanged $dst"
        return 0
    fi

    priv mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        bak="${dst}.bak.$(date +%Y%m%d-%H%M%S).$$"
        priv cp -a "$dst" "$bak"
        log "backed up $dst to $bak"
    fi
    priv install -m 755 "$src" "$dst"
    log "installed $dst"
}

# This repo ships dwm only. A leftover i3 install can still win at boot through
# a session entry or a stale desktop file, so remove it once dwm is in place.
remove_legacy_i3() {
    local pkg dir bak
    local old_pkgs=()

    case "$PKG" in
        apt) local candidates=(i3 i3-wm i3status i3lock i3blocks) ;;
        dnf|zypper) local candidates=(i3 i3status i3lock i3blocks) ;;
        pacman) local candidates=(i3-wm i3status i3lock i3blocks) ;;
        *) local candidates=() ;;
    esac

    for pkg in "${candidates[@]}"; do
        if pkg_installed "$pkg"; then
            old_pkgs+=("$pkg")
        fi
    done

    if [ "${#old_pkgs[@]}" -eq 0 ]; then
        log "old i3 packages: none installed"
    elif [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would remove old i3 packages: ${old_pkgs[*]}"
    else
        case "$PKG" in
            apt) priv apt-get purge -y "${old_pkgs[@]}" ;;
            dnf) priv dnf remove -y "${old_pkgs[@]}" ;;
            pacman) priv pacman -Rns --noconfirm "${old_pkgs[@]}" ;;
            zypper) priv zypper --non-interactive remove "${old_pkgs[@]}" ;;
        esac || log "warning: could not remove ${old_pkgs[*]}; remove it by hand"
        log "removed old i3 packages: ${old_pkgs[*]}"
    fi

    for dir in "$CONFIG_DIR/i3" "$CONFIG_DIR/i3status"; do
        [ -d "$dir" ] || continue
        if [ "$DRY_RUN" -eq 1 ]; then
            log "dry-run: would move old i3 config $dir aside"
            continue
        fi
        bak="$dir.bak.$(date +%Y%m%d-%H%M%S).$$"
        mv "$dir" "$bak"
        log "moved old i3 config $dir to $bak"
    done
}

# Build a pinned suckless tree with our config.h and install it into BIN_DIR.
build_suckless() {
    local name="$1" src_rel="$2" cfg_rel="$3" build_dir

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would build $name from $src_rel using $cfg_rel"
        return 0
    fi

    build_dir="$(mktemp -d)" || fail "mktemp failed"
    cp -a "$SCRIPT_DIR/$src_rel/." "$build_dir/" || fail "copy $src_rel failed"
    cp "$SCRIPT_DIR/$cfg_rel" "$build_dir/config.h" || fail "copy $cfg_rel failed"
    touch "$build_dir/config.h"

    if ! ( cd "$build_dir" && make clean >/dev/null 2>&1; make ) >"$build_dir/build.log" 2>&1; then
        printf '[thisforoldpc] %s build failed\n' "$name" >&2
        cat "$build_dir/build.log" >&2
        rm -rf "$build_dir"
        return 1
    fi

    if ! priv install -Dm755 "$build_dir/$name" "$BIN_DIR/$name"; then
        rm -rf "$build_dir"
        return 1
    fi
    rm -rf "$build_dir"
    log "built and installed $BIN_DIR/$name"
}

write_system_file() {
    local src="$1" dst="$2" label="$3"

    [ -f "$src" ] || fail "missing payload: $src"

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        log "$label: $dst already exists; keeping it"
        return 0
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would write $label to $dst"
        return 0
    fi

    priv mkdir -p "$(dirname "$dst")"
    priv tee "$dst" >/dev/null < "$src"
    log "$label: wrote $dst"
}

# Same keep-if-present rule as write_system_file, with an explicit mode so an
# init script can be installed executable.
install_system_file() {
    local src="$1" dst="$2" label="$3" mode="${4:-644}"

    [ -f "$src" ] || fail "missing payload: $src"

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        log "$label: $dst already exists; keeping it"
        return 0
    fi

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would write $label to $dst"
        return 0
    fi

    priv mkdir -p "$(dirname "$dst")"
    priv install -m "$mode" "$src" "$dst"
    log "$label: wrote $dst"
}

# Enable an init service when the distribution ships one. Deliberately no-op on
# systemd: this installer never calls systemctl.
enable_service() {
    local name="$1"

    case "$INIT_SYSTEM" in
        openrc) command_exists rc-update || return 0 ;;
        sysvinit) command_exists update-rc.d || return 0 ;;
        *) return 0 ;;
    esac

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would enable $name at boot"
        return 0
    fi

    case "$INIT_SYSTEM" in
        openrc) rc-update add "$name" default >/dev/null 2>&1 || return 0 ;;
        sysvinit) update-rc.d "$name" defaults >/dev/null 2>&1 || return 0 ;;
    esac
    log "enabled $name at boot"
}

start_service() {
    local name="$1"

    [ "$DRY_RUN" -eq 1 ] && { log "dry-run: would start $name"; return 0; }

    case "$INIT_SYSTEM" in
        openrc)
            command_exists rc-service || return 0
            rc-service "$name" start >/dev/null 2>&1 || true
            ;;
        sysvinit)
            [ -x "/etc/init.d/$name" ] || return 0
            "/etc/init.d/$name" start >/dev/null 2>&1 || true
            ;;
    esac
}

# Firefox reads user.js on start and overlays chrome/*.css on its own UI. The
# files go into every profile that has run at least once; on a fresh home a
# default profile is seeded so the first launch is already themed.
install_firefox_theme() {
    local ff_dir="$HOME/.mozilla/firefox"
    local src="$SCRIPT_DIR/configs/firefox"
    local profile seeded=0

    [ -f "$src/user.js" ] || fail "missing payload: $src/user.js"

    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install the Firefox theme into profiles under $ff_dir"
        return 0
    fi

    mkdir -p "$ff_dir"

    for profile in "$ff_dir"/*/; do
        [ -d "$profile" ] || continue
        # prefs.js means Firefox has run; user.js means we already seeded it.
        { [ -f "$profile/prefs.js" ] || [ -f "$profile/user.js" ]; } || continue
        seeded=1
        install_abs_to "$src/user.js" "${profile}user.js"
        install_abs_to "$src/chrome/userChrome.css" "${profile}chrome/userChrome.css"
        install_abs_to "$src/chrome/userContent.css" "${profile}chrome/userContent.css"
    done

    if [ "$seeded" -eq 0 ] && [ ! -f "$ff_dir/profiles.ini" ]; then
        profile="$ff_dir/tfop.default-release/"
        mkdir -p "${profile}chrome"
        cp "$src/user.js" "${profile}user.js"
        cp "$src/chrome/userChrome.css" "${profile}chrome/userChrome.css"
        cp "$src/chrome/userContent.css" "${profile}chrome/userContent.css"
        cat > "$ff_dir/profiles.ini" <<'EOF'
[General]
StartWithLastProfile=1

[Profile0]
Name=default-release
IsRelative=1
Path=tfop.default-release
Default=1
EOF
        log "seeded Firefox profile $profile"
    elif [ "$seeded" -eq 0 ]; then
        log "Firefox theme: no profile with prefs.js yet; start Firefox once, then rerun install.sh"
    fi
}

# Debian and Devuan get two extra apt sources before package lookup:
# the XLibre repository (a maintained Xorg fork that still supports old GPUs)
# and the release backports (a current Neovim and Firefox on an old release).
# Everything is written deb822 style, kept if it already exists, and skipped
# on other apt distributions or with TFOP_BACKPORTS=0.
os_id() {
    [ -r /etc/os-release ] || { printf 'unknown\n'; return 0; }
    ( . /etc/os-release; printf '%s\n' "${ID:-unknown}" )
}

os_codename() {
    [ -r /etc/os-release ] || return 0
    ( . /etc/os-release; printf '%s\n' "${VERSION_CODENAME:-${UBUNTU_CODENAME:-}}" )
}

apt_source_mentions() {
    local pattern="$1" file
    for file in /etc/apt/sources.list /etc/apt/sources.list.d/*.list \
                /etc/apt/sources.list.d/*.sources; do
        [ -f "$file" ] || continue
        grep -qs -- "$pattern" "$file" && return 0
    done
    return 1
}

# Root-owned file from stdin. Keeps an existing file, logs in dry-run.
write_root_file() {
    local dst="$1" label="$2"
    if [ -e "$dst" ]; then
        log "$label: $dst already exists; keeping it"
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would write $label to $dst"
        return 0
    fi
    priv mkdir -p "$(dirname "$dst")"
    priv tee "$dst" >/dev/null
    APT_REPO_CHANGED=1
    log "$label: wrote $dst"
}

apt_repo_deps() {
    local dep need=()
    for dep in curl gnupg ca-certificates; do
        pkg_installed "$dep" || need+=("$dep")
    done
    [ "${#need[@]}" -eq 0 ] && return 0
    if [ "$DRY_RUN" -eq 1 ]; then
        log "dry-run: would install ${need[*]} for the repository keys"
        return 0
    fi
    apt_update_once || true
    priv apt-get install -y --no-install-recommends "${need[@]}" || return 1
}

# A suite that is not published would make apt-get update fail for the whole
# run, so the Release file is checked before the source is written.
repo_has_suite() {
    curl -fsSL -o /dev/null --max-time 20 "$1" >/dev/null 2>&1
}

setup_xlibre_repo() {
    local id="$1" codename="$2" keyring uri components arch
    arch="$(dpkg --print-architecture)"

    case "$id" in
        debian)
            keyring=/etc/apt/keyrings/xlibre-deb.asc
            uri=https://xlibre-deb.github.io/debian/
            components=main
            apt_repo_deps || { log "XLibre repo: key tools unavailable; keeping Xorg"; return 0; }
            if [ ! -f "$keyring" ]; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    log "dry-run: would download the XLibre key to $keyring"
                else
                    priv mkdir -p "$(dirname "$keyring")"
                    if ! curl -fsSL https://xlibre-deb.github.io/key.asc |
                         priv tee "$keyring" >/dev/null; then
                        log "XLibre repo: key download failed; keeping Xorg"
                        return 0
                    fi
                    priv chmod a+r "$keyring"
                    APT_REPO_CHANGED=1
                    log "XLibre repo: wrote $keyring"
                fi
            fi
            ;;
        devuan)
            keyring=/usr/share/keyrings/NexusSfan.pgp
            uri=https://xlibre-debian.github.io/devuan/
            # Freia tracks Devuan testing; everything else is stable.
            case "$codename" in
                freia) components=testing ;;
                *) components=stable ;;
            esac
            apt_repo_deps || { log "XLibre repo: key tools unavailable; keeping Xorg"; return 0; }
            if [ ! -f "$keyring" ]; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    log "dry-run: would download the XLibre key to $keyring"
                else
                    priv mkdir -p "$(dirname "$keyring")"
                    if ! curl -fsSL https://mrchicken.nexussfan.cz/publickey.asc |
                         gpg --dearmor | priv tee "$keyring" >/dev/null; then
                        log "XLibre repo: key download failed; keeping Xorg"
                        return 0
                    fi
                    priv chmod a+r "$keyring"
                    APT_REPO_CHANGED=1
                    log "XLibre repo: wrote $keyring"
                fi
            fi
            uri="${uri%/}/" # keep the trailing slash explicit
            ;;
        *)
            log "XLibre repo: $id is not supported here; keeping Xorg"
            return 0
            ;;
    esac

    if [ "$DRY_RUN" -eq 0 ] && ! repo_has_suite "${uri}dists/${codename}/Release"; then
        log "XLibre repo: no $codename suite; keeping Xorg"
        return 0
    fi

    XLIBRE_REPO_OK=1
    write_root_file /etc/apt/sources.list.d/xlibre-deb.sources "XLibre repo" <<EOF
Types: deb
URIs: ${uri}
Suites: ${codename}
Components: ${components}
Architectures: ${arch}
Signed-By: ${keyring}
EOF
}

setup_backports() {
    local id="$1" codename="$2" uri keyring
    [ -n "$codename" ] || { log "backports: no release codename; skipping"; return 0; }

    case "$id" in
        debian)
            uri=http://deb.debian.org/debian
            keyring=/usr/share/keyrings/debian-archive-keyring.gpg
            ;;
        devuan)
            uri=http://deb.devuan.org/merged
            keyring=/usr/share/keyrings/devuan-archive-keyring.gpg
            ;;
        *) return 0 ;;
    esac

    if apt_source_mentions "${codename}-backports"; then
        log "backports: ${codename}-backports already enabled"
    else
        [ -f "$keyring" ] || { log "backports: $keyring missing; skipping"; return 0; }
        if [ "$DRY_RUN" -eq 0 ] &&
           ! repo_has_suite "${uri}/dists/${codename}-backports/Release"; then
            log "backports: no ${codename}-backports suite; skipping"
            return 0
        fi
        write_root_file "/etc/apt/sources.list.d/${codename}-backports.sources" \
            "backports" <<EOF
Types: deb
URIs: ${uri}
Suites: ${codename}-backports
Components: main
Signed-By: ${keyring}
EOF
    fi

    # Only the whitelisted apps come from backports. Priority 500 lets apt
    # pick the newer stable version without -t on every command, while the
    # rest of the system stays on the release. The pin is written even when
    # the distribution already ships a backports entry.
    write_root_file /etc/apt/preferences.d/tfop-backports.pref "backports pin" <<EOF
Package: neovim firefox-esr
Pin: release n=${codename}-backports
Pin-Priority: 500
EOF
}

setup_apt_repos() {
    local id codename
    id="$(os_id)"
    codename="$(os_codename)"

    case "$id" in
        debian|devuan) ;;
        *)
            log "repos: $id is not Debian or Devuan; keeping the distro repositories"
            return 0
            ;;
    esac

    # --xorg is the opt-out from the third-party X server and its repository.
    if [ "$XSERVER_PREF" = xorg ]; then
        log "XLibre repo: skipped because --xorg was requested"
    elif apt_source_mentions xlibre; then
        log "XLibre repo: already configured"
        XLIBRE_REPO_OK=1
    else
        setup_xlibre_repo "$id" "$codename"
    fi

    if [ "${TFOP_BACKPORTS:-1}" = 0 ]; then
        log "backports: disabled by TFOP_BACKPORTS=0"
    else
        setup_backports "$id" "$codename"
    fi

    if [ "$APT_REPO_CHANGED" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
        if ! priv apt-get update; then
            log "repos: apt-get update reported errors; the new sources stay in place"
        fi
        # A broken third-party source must not abort the run: mark the refresh
        # as attempted and let the existing lists drive the install.
        APT_UPDATED=1
    fi
}

if [ "$PKG" = apt ]; then
    setup_apt_repos
fi

# apt needs current metadata before candidate lookup on a fresh system.
# Dry-run stays read-only, so it cannot refresh package lists.
if [ "$PKG" = apt ] && [ "$DRY_RUN" -eq 0 ]; then
    apt_update_once
fi

# Fixed core. These names are candidates, not profiles.
# XLibre is a drop-in fork of the Xorg server that still supports old GPUs.
# Auto uses it once its repository is configured (or it is already installed)
# and falls back to Xorg, so a missing repository never breaks the install.
xlibre_installed() {
    pkg_installed xlibre || pkg_installed xlibre-meta || pkg_installed xserver-xlibre
}

# A display manager or a remote session server starts the X server itself.
# XLibre replaces that binary, and a greeter or xrdp session that cannot start
# it leaves the machine at a failed login. Auto therefore keeps Xorg there;
# --xlibre overrides.
dm_present() {
    command -v lightdm >/dev/null 2>&1 ||
        command -v gdm3 >/dev/null 2>&1 ||
        command -v sddm >/dev/null 2>&1 ||
        command -v lxdm >/dev/null 2>&1 ||
        command -v xdm >/dev/null 2>&1 ||
        pkg_installed xrdp ||
        pkg_installed x2goserver
}

case "$XSERVER_PREF" in
    auto)
        XSERVER_PKG="$(resolve_pkg xlibre xlibre-meta xserver-xlibre)" || XSERVER_PKG=""
        if [ -n "$XSERVER_PKG" ]; then
            if dm_present; then
                log "warning: a greeter or remote session server is installed; XLibre replaces its X server (use --xorg to keep Xorg)"
            fi
        else
            log "XLibre not available; falling back to Xorg"
            XSERVER_PKG="$(resolve_pkg xserver-xorg xorg-server xorg xorg-x11-server-Xorg xorg-x11-server)" ||
                fail "no X server package found"
        fi
        ;;
    xlibre)
        if dm_present; then
            log "warning: a display manager is installed; XLibre replaces its X server"
        fi
        XSERVER_PKG="$(resolve_pkg xlibre xlibre-meta xserver-xlibre)" ||
            fail "XLibre packages not found; check the repository and network (see README)"
        ;;
    xorg)
        XSERVER_PKG="$(resolve_pkg xserver-xorg xorg-server xorg xorg-x11-server-Xorg xorg-x11-server)" ||
            fail "no Xorg package found"
        ;;
esac
append_core "$XSERVER_PKG"
# Devuan ships the repository key as a package; Debian does not, so this is
# optional and filtered by the package manager.
add_optional "xlibre keyring" xlibre-archive-keyring
log "X server: $XSERVER_PKG (init: $INIT_SYSTEM)"
add_core "xinit" xinit xorg-xinit xorg-x11-xinit
add_core "xauth" xauth xorg-xauth xorg-x11-xauth
add_core "xrdb" x11-xserver-utils xorg-xrdb xorg-x11-server-utils xorg-x11-utils
add_core "dmenu" dmenu
add_core "xterm" xterm
add_core "pcmanfm" pcmanfm
add_core "feh" feh
add_core "neovim" neovim
add_core "xdg-utils" xdg-utils
add_core "xclip" xclip
add_core "w3m" w3m
add_core "dbus session" dbus-x11 dbus

# dwm and st are built from the pinned trees in vendor/, so the compiler and
# the X11/Xft/Xinerama headers are required, not optional.
add_core "compiler" gcc
add_core "make" make
add_core "X11 headers" libx11-dev libX11-devel libx11
add_core "Xft headers" libxft-dev libXft-devel libxft
add_core "Xinerama headers" libxinerama-dev libXinerama-devel libxinerama
add_core "fontconfig headers" libfontconfig1-dev fontconfig-devel fontconfig
add_core "harfbuzz headers" libharfbuzz-dev harfbuzz-devel harfbuzz

# Browser is best effort on very old or 32-bit releases. w3m is always present.
BROWSER_PKG="$(resolve_pkg firefox-esr firefox MozillaFirefox || true)"
if [ -n "$BROWSER_PKG" ]; then
    append_core "$BROWSER_PKG"
else
    log "skip browser: no firefox package found; w3m is the fallback"
fi

# Functional extras. Missing extras warn and continue. dwm has no system tray,
# so there is no applet here: Wi-Fi uses nmtui, volume uses the media keys.
add_optional "network manager" network-manager NetworkManager networkmanager
# elogind conflicts with systemd, so it is only offered where systemd is absent.
if [ "$INIT_SYSTEM" != systemd ]; then
    add_optional "seat management" elogind
fi
add_optional "polkit agent" lxpolkit
add_optional "audio tools" alsa-utils
add_optional "brightness control" brightnessctl
add_optional "screenshots" scrot
add_optional "screen locker" xsecurelock
add_optional "notifications" dunst
add_optional "wifi toggle" rfkill
add_optional "gvfs" gvfs
add_optional "udisks2" udisks2
add_optional "lxmenu-data" lxmenu-data
add_optional "pdf tools" mupdf
add_optional "power management" tlp
add_optional "iwlwifi firmware" firmware-iwlwifi linux-firmware kernel-firmware
add_optional "ipw2x00 firmware" firmware-ipw2x00
add_optional "realtek firmware" firmware-realtek
add_optional "atheros firmware" firmware-atheros
add_optional "broadcom firmware" firmware-brcm80211
add_optional "misc firmware" firmware-misc-nonfree

setup_daily_apps

# The compositor is what makes the tiling look finished: shadows between
# windows and a short fade. TFOP_COMPOSITOR=none skips it entirely.
if [ "$COMPOSITOR_MODE" != none ]; then
    add_optional "compositor" picom
fi

# zram needs a different provider per init system. systemd keeps
# zram-generator; OpenRC and sysvinit use zram-tools plus a small init script.
case "$INIT_SYSTEM" in
    systemd)
        ZRAM_PKG="$(resolve_pkg zram-generator zram-tools zram-config zram-init || true)"
        ;;
    *)
        ZRAM_PKG="$(resolve_pkg zram-tools zram-init zram-config zram-generator || true)"
        ;;
esac
if [ -n "$ZRAM_PKG" ]; then
    append_optional "$ZRAM_PKG"
else
    log "skip zram: no zram package found on this release"
fi

install_packages "core" "${CORE_PACKAGES[@]}"
install_packages "optional" "${OPTIONAL_PACKAGES[@]}"

build_suckless dwm vendor/dwm-6.5 configs/dwm/config.h ||
    fail "dwm build failed; install build-essential and the X11/Xft/Xinerama/fontconfig headers"

if ! build_suckless st vendor/st-luke configs/st/config.h; then
    log "st build failed; tfop-term falls back to stterm or xterm"
fi

# The bar text. slstatus writes status2d colours into the root window name.
if ! build_suckless slstatus vendor/slstatus-1.1 configs/slstatus/config.h; then
    log "slstatus build failed; the dwm bar will be empty"
fi

# dwm and st are installed now, so the old i3 session can go away for good.
remove_legacy_i3

case "${ZRAM_PKG:-}" in
    zram-generator)
        if [ "$DRY_RUN" -eq 1 ] || pkg_installed "$ZRAM_PKG"; then
            write_system_file "$ZRAM_CONFIG" "$ZRAM_DROPIN" "zram config"
        else
            log "skip zram config: $ZRAM_PKG was not installed"
        fi
        ;;
    zram-tools)
        if [ "$DRY_RUN" -eq 1 ] || pkg_installed "$ZRAM_PKG"; then
            install_system_file "$SCRIPT_DIR/configs/init/zramswap.default" "/etc/default/zramswap" "zram defaults" 644
            if [ "$INIT_SYSTEM" = openrc ]; then
                install_system_file "$SCRIPT_DIR/configs/init/zramswap.openrc" "/etc/init.d/zramswap" "zram init script" 755
            elif [ "$INIT_SYSTEM" = sysvinit ]; then
                install_system_file "$SCRIPT_DIR/configs/init/zramswap.sysv" "/etc/init.d/zramswap" "zram init script" 755
            elif [ "$INIT_SYSTEM" = systemd ]; then
                log "zram-tools: defaults written; enable zramswap.service manually"
            else
                log "zram-tools: init system $INIT_SYSTEM has no service hook here"
            fi
            if [ "$INIT_SYSTEM" = openrc ] || [ "$INIT_SYSTEM" = sysvinit ]; then
                enable_service zramswap
                start_service zramswap
            fi
        else
            log "skip zram config: $ZRAM_PKG was not installed"
        fi
        ;;
    zram-init)
        log "zram-init ships its own service; enable it with your init system"
        ;;
    zram-config)
        log "zram-config uses distro config; see README for lz4 and half-RAM values"
        ;;
esac

# Session helpers need their init services on non-systemd systems. systemd
# handles dbus and elogind itself, and this script never calls systemctl.
if [ "$INIT_SYSTEM" = openrc ] || [ "$INIT_SYSTEM" = sysvinit ]; then
    for svc in dbus elogind tlp; do
        if [ -e "/etc/init.d/$svc" ]; then
            enable_service "$svc"
        fi
    done
fi

install_file "configs/X11/Xresources" "X11/Xresources"
install_file "configs/dunst/dunstrc" "dunst/dunstrc"
install_file "configs/nvim/init.lua" "nvim/init.lua"
install_file "configs/gtk-3.0/settings.ini" "gtk-3.0/settings.ini"
install_file "configs/gtk-3.0/gtk.css" "gtk-3.0/gtk.css"
install_file "configs/picom/picom.conf" "picom/picom.conf"
install_file "configs/zathura/zathurarc" "zathura/zathurarc"
install_file "configs/mpv/mpv.conf" "mpv/mpv.conf"
install_file "configs/cava/config" "cava/config"
install_file "configs/fastfetch/config.jsonc" "fastfetch/config.jsonc"
install_file "configs/wallpaper/darkmatter.png" "wallpaper/darkmatter.png"
install_file "configs/dwm/browser.sh" "dwm/browser.sh" 755
install_file "configs/dwm/audio.sh" "dwm/audio.sh" 755
install_file "configs/dwm/power.sh" "dwm/power.sh" 755
install_file "configs/bash/bashrc" "tfop/bashrc"
hook_bashrc
install_file_to "configs/xinit/xinitrc" "$HOME/.xinitrc" 755
install_bin "configs/dwm/term.sh" "$BIN_DIR/tfop-term"
install_bin "configs/xinit/session.sh" "$BIN_DIR/tfop-session"
install_firefox_theme
set_default_apps

log "done. start X with startx"
