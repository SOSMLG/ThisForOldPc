#!/bin/sh
# Volume control with a small backend fallback: PipeWire, PulseAudio, ALSA.
# Usage: audio.sh up|down|mute

action="${1:-}"
case "$action" in
    up|down|mute) ;;
    *)
        printf 'usage: %s up|down|mute\n' "$0" >&2
        exit 2
        ;;
esac

if command -v wpctl >/dev/null 2>&1; then
    case "$action" in
        up) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ ;;
        down) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;;
        mute) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    esac
    exit 0
fi

if command -v pactl >/dev/null 2>&1; then
    case "$action" in
        up) pactl set-sink-volume @DEFAULT_SINK@ +5% ;;
        down) pactl set-sink-volume @DEFAULT_SINK@ -5% ;;
        mute) pactl set-sink-mute @DEFAULT_SINK@ toggle ;;
    esac
    exit 0
fi

if command -v amixer >/dev/null 2>&1; then
    case "$action" in
        up) level='5%+' ;;
        down) level='5%-' ;;
        mute) level='toggle' ;;
    esac
    if amixer -q sset Master "$level" >/dev/null 2>&1; then
        exit 0
    fi
    amixer -q sset PCM "$level" >/dev/null 2>&1
    exit $?
fi

printf 'no volume backend found (wpctl, pactl, or amixer)\n' >&2
exit 1
