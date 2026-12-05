#!/bin/sh
# Session menu for dwm: lock, suspend, reboot, shutdown, logout.
#
# One dmenu list, explicit choices, and every action guarded so a system
# without logind still falls back to the plain init commands. Nothing here
# runs without a selection.

notify() {
    if command -v dunstify >/dev/null 2>&1; then
        dunstify -t 4000 "session" "$1" >/dev/null 2>&1
    else
        printf '%s\n' "$1" >&2
    fi
}

choice=$(printf '%s\n' lock suspend reboot shutdown logout |
    dmenu -i -p "session:" -fn "DejaVu Sans Mono:size=10" \
        -nb "#0B0D10" -nf "#E8E3D9" -sb "#E5484D" -sf "#0B0D10") || exit 0

[ -n "$choice" ] || exit 0

case "$choice" in
    lock)
        for locker in slock xsecurelock i3lock xlock; do
            if command -v "$locker" >/dev/null 2>&1; then
                exec "$locker"
            fi
        done
        notify "no screen locker installed"
        ;;
    suspend)
        if command -v loginctl >/dev/null 2>&1 && loginctl suspend 2>/dev/null; then
            exit 0
        fi
        if command -v zzz >/dev/null 2>&1; then
            exec zzz
        fi
        if command -v systemctl >/dev/null 2>&1; then
            exec systemctl suspend
        fi
        notify "no suspend command found"
        ;;
    reboot)
        if command -v loginctl >/dev/null 2>&1 && loginctl reboot 2>/dev/null; then
            exit 0
        fi
        if command -v systemctl >/dev/null 2>&1; then
            systemctl reboot || notify "reboot failed; run it as root"
        else
            shutdown -r now || notify "reboot failed; run it as root"
        fi
        ;;
    shutdown)
        if command -v loginctl >/dev/null 2>&1 && loginctl poweroff 2>/dev/null; then
            exit 0
        fi
        if command -v systemctl >/dev/null 2>&1; then
            systemctl poweroff || notify "shutdown failed; run it as root"
        else
            shutdown -h now || notify "shutdown failed; run it as root"
        fi
        ;;
    logout)
        pkill -x dwm 2>/dev/null || notify "dwm is not running"
        ;;
esac
