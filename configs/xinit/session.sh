#!/bin/sh
# Session body for dwm. xinitrc starts this inside one dbus session, so dunst,
# picom, slstatus and every app share the same bus address.
#
# Started by ~/.xinitrc as /usr/local/bin/tfop-session.

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

have() {
    command -v "$1" >/dev/null 2>&1
}

running() {
    have pgrep && pgrep -x "$1" >/dev/null 2>&1
}

# One compositor, only when installed and not disabled.
if [ "${TFOP_COMPOSITOR:-auto}" != none ] && have picom; then
    picom --config "$CONFIG_DIR/picom/picom.conf" >/dev/null 2>&1 &
fi

if have dunst; then
    dunst >/dev/null 2>&1 &
fi

# Audio: PipeWire when both halves are installed, PulseAudio otherwise. Both
# are started inside the session bus so the mixer keys and Firefox see one sink.
if have pipewire && have pipewire-pulse; then
    running pipewire || { pipewire >/dev/null 2>&1 & }
    running pipewire-pulse || { pipewire-pulse >/dev/null 2>&1 & }
    if have wireplumber; then
        running wireplumber || { wireplumber >/dev/null 2>&1 & }
    fi
elif have pulseaudio; then
    pulseaudio --start --exit-idle-time=-1 >/dev/null 2>&1 || true
fi

if [ -x /usr/local/bin/slstatus ]; then
    /usr/local/bin/slstatus >/dev/null 2>&1 &
fi

export TERMINAL=tfop-term

if [ -x /usr/local/bin/dwm ]; then
    exec /usr/local/bin/dwm
fi

exec dwm
