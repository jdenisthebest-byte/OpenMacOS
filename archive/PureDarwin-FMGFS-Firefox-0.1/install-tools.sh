#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
prefix=${1:-"$HOME/.local"}
mkdir -p "$prefix/bin" "$prefix/share/fmg"
install -m 644 "$base/fmg.py" "$prefix/share/fmg/fmg.py"
install -m 755 "$base/pd-firefox" "$prefix/bin/pd-firefox"
if command -v cargo >/dev/null 2>&1; then
    cargo test --offline --manifest-path "$base/fmg/Cargo.toml"
    cargo build --release --offline --manifest-path "$base/fmg/Cargo.toml"
    python3 "$base/tests/cross_engine.py" "$base/fmg/target/release/fmgfs"
    install -m 755 "$base/fmg/target/release/fmgfs" "$prefix/bin/fmgfs"
else
    printf '%s\n' 'Cargo missing: Rust FMG engine not installed; Python reference available.' >&2
fi
cat > "$prefix/bin/fmg" <<'SH'
#!/bin/sh
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ -x "$base/fmgfs" ]; then exec "$base/fmgfs" "$@"; fi
exec python3 "$base/../share/fmg/fmg.py" "$@"
SH
chmod 755 "$prefix/bin/fmg"
printf 'Tools installed under %s/bin\n' "$prefix"
