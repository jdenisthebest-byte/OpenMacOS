#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
prefix=${1:-"$HOME/.local"}
mkdir -p "$prefix/bin" "$prefix/share/fmg"
for f in fmg.py fmg_v1.py fmg_browser.py fmg_chromium.py fmg_launch.py; do install -m 644 "$base/$f" "$prefix/share/fmg/$f"; done
for f in pd-firefox pd-chrome pd-chromium; do install -m 755 "$base/$f" "$prefix/bin/$f"; done
cat > "$prefix/bin/fmg" <<'EOF'
#!/bin/sh
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec python3 "$base/../share/fmg/fmg.py" "$@"
EOF
chmod 755 "$prefix/bin/fmg"
printf '%s\n' 'FMG v0.6 requires Python 3.10+ and native libzstd. Optional libz accelerates CRC. Rust v1 source is retained separately.'
