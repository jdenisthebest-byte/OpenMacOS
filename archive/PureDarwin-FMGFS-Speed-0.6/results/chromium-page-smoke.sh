#!/bin/sh
# Run as an unprivileged user inside a complete Linux GUI/session environment.
# Intentionally does not disable Chromium's sandbox.
set -eu
: "${HOME:?HOME must be set}"
: "${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR must point to a private session runtime dir}"
[ "$(id -u)" -ne 0 ] || { echo 'Refusing to run Chromium as root' >&2; exit 2; }
[ -d "$XDG_RUNTIME_DIR" ] && [ "$(stat -c %a "$XDG_RUNTIME_DIR" 2>/dev/null || stat -f %Lp "$XDG_RUNTIME_DIR")" = 700 ] || { echo 'XDG_RUNTIME_DIR must be mode 0700' >&2; exit 2; }
command -v fc-match >/dev/null 2>&1 || { echo 'Fontconfig tools missing' >&2; exit 2; }
fc-match sans >/dev/null
command -v dbus-run-session >/dev/null 2>&1 || { echo 'dbus-run-session missing' >&2; exit 2; }
BROWSER=${BROWSER:-chromium}
PAGE=${1:?usage: chromium-page-smoke.sh /absolute/path/to/test.html}
case "$PAGE" in /*) ;; *) echo 'Page path must be absolute' >&2; exit 2;; esac
PROFILE=$(mktemp -d "${TMPDIR:-/tmp}/fmg-chromium-profile.XXXXXX")
trap 'rm -rf "$PROFILE"' EXIT HUP INT TERM
exec dbus-run-session -- "$BROWSER" --headless=new --disable-dev-shm-usage --no-first-run --no-default-browser-check --user-data-dir="$PROFILE" --dump-dom "file://$PAGE"
