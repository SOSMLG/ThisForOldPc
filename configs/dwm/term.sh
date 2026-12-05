#!/bin/sh
# ThisForOldPc terminal selector.
# Deployed as /usr/local/bin/tfop-term so dwm never has to be rebuilt when the
# available terminal changes: st first, then Debian's stterm, then xterm.
for t in st stterm xterm; do
    if command -v "$t" >/dev/null 2>&1; then
        exec "$t" "$@"
    fi
done

printf 'tfop-term: no terminal found (tried st, stterm, xterm)\n' >&2
exit 127
