#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
prefix=${1:-"$HOME/.local"}
mkdir -p "$prefix/bin" "$prefix/share/fmg"
for f in fmg.py fmg_native.py fmg_v1.py fmg_browser.py fmg_chromium.py fmg_launch.py; do install -m 644 "$base/$f" "$prefix/share/fmg/$f"; done
for f in pd-firefox pd-chrome pd-chromium; do install -m 755 "$base/$f" "$prefix/bin/$f"; done
cat > "$prefix/bin/fmg" <<'EOF'
#!/bin/sh
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec python3 "$base/../share/fmg/fmg.py" "$@"
EOF
chmod 755 "$prefix/bin/fmg"
if [ "$(uname -s)" = Linux ] && [ "$(uname -m)" = x86_64 ] && command -v cc >/dev/null 2>&1; then
    build=$(mktemp -d)
    trap 'rm -rf "$build"' EXIT HUP INT TERM
    cc -std=c11 -O2 -Wall -Wextra -D_FORTIFY_SOURCE=2 -fstack-protector-strong "$base/pd-chromium-fast.c" -o "$build/pd-chromium-fast"
    install -m 755 "$build/pd-chromium-fast" "$prefix/bin/pd-chromium-fast"
    if cc -std=c11 -O3 -Wall -Wextra -Werror -fPIC -shared -pthread -D_FORTIFY_SOURCE=2 -fstack-protector-strong "$base/fmg_native.c" -o "$build/libfmg_native.so" -lzstd -ldeflate; then
        install -m 755 "$build/libfmg_native.so" "$prefix/share/fmg/libfmg_native.so"
    else
        printf '%s\n' 'Native extractor unavailable; using Python fallback (install zstd and libdeflate development headers to enable).'
        rm -f "$prefix/share/fmg/libfmg_native.so"
    fi
    rm -rf "$build"
    trap - EXIT HUP INT TERM
else
    printf '%s\n' 'Optional native launcher requires an x86-64 Linux C compiler; use pd-chromium instead.'
fi
printf '%s\n' 'FMG 2.0 Final Beta requires Python 3.10+ and native libzstd. Optional libz accelerates CRC. Rust v1 source is retained separately.'
