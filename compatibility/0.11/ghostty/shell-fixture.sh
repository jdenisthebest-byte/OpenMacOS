#!/bin/zsh
set -eu

test -t 0 && test -t 1
test -n "${OPENMAC_GHOSTTY_PROOF:-}"
machine=$(uname -m)
device=${TTY:?Zsh did not detect the terminal device}
printf 'OPENMAC Ghostty terminal test\n\n'
printf 'Architecture  %s\nTerminal      %s\n\n' "$machine" "$device"
printf '%s\n' "$device" >"$OPENMAC_GHOSTTY_PROOF"
exec /bin/zsh -fi
