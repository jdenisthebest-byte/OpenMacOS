#!/bin/sh
set -eu
: "${LLVM_NM:=llvm-nm}"
test "$#" -eq 2 || { echo "usage: $0 /path/NetNewsWire.app /path/to/CloudKit" >&2; exit 2; }
bundle=$1
library=$2
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export LC_ALL=C
"$LLVM_NM" -g -j -U "$library" | sort -u > "$temp/exports"
for path in 'MacOS/NetNewsWire' 'Frameworks/Account.framework/Versions/A/Account'; do
  "$LLVM_NM" -m -u -arch x86_64 "$bundle/Contents/$path" > "$temp/nm"
  awk '/ \(from CloudKit\)$/ { print $(NF-2) }' "$temp/nm" | sort -u > "$temp/required"
  test -s "$temp/required" || { echo "No CloudKit imports captured for $path" >&2; exit 2; }
  comm -23 "$temp/required" "$temp/exports" > "$temp/missing"
  total=$(wc -l < "$temp/required")
  missing=$(wc -l < "$temp/missing")
  echo "$path: $((total-missing))/$total CloudKit imports have matching exported symbols"
  if test "$missing" -ne 0; then
    echo "Unresolved in this build:"
    sed 's/^/  /' "$temp/missing"
  fi
done
echo "Symbol-name audit only; it does not prove method, runtime, or application compatibility."
