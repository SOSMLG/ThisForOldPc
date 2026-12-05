#!/bin/sh
# Open Firefox, Firefox ESR, or w3m in the terminal.

if command -v firefox >/dev/null 2>&1; then
    exec firefox "$@"
fi
if command -v firefox-esr >/dev/null 2>&1; then
    exec firefox-esr "$@"
fi
exec tfop-term -e w3m "$@"
