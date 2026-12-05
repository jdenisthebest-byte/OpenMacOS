#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
build="${1:?Select the VM-tested build directory}"
receipt="${2:?Select the VM-tested receipt log}"
[[ "$build" =~ ^build-(attributed|kvo|final|string|objects|undo|archive|secure|combined)$ ]]
[[ "$receipt" =~ ^[a-z-]+-guest\.log$ ]]
package=PureDarwin-Ghostty-Foundation-0.2
out="$PWD/delivery/$package"
mkdir -p "$out"/{Binaries,Evidence,upstream,Licenses}
cp -a Sources DataPort AttributedPort Port Tests build-darwin.sh relocate-base.py "$out/"
rm -f "$out/DataPort/FoundationsMore.pre-notify"
cp "$build/Foundation" "$build/fixture" "$out/Binaries/"
cp Evidence/"$receipt" Evidence/attributed-first-guest.log Evidence/attributed-kvo-guest.log "$out/Evidence/"
cp Evidence/"${receipt%-guest.log}"-missing.tsv "$out/Evidence/"
cp upstream/{swift-foundation-6.0.3,swift-collections-1.1.4,cmark-0.31.1}.tar.gz "$out/upstream/"
cp upstream/swift-foundation-swift-6.0.3-RELEASE/LICENSE.md "$out/Licenses/SwiftFoundation-LICENSE.md"
cp upstream/swift-collections-1.1.4/LICENSE.txt "$out/Licenses/SwiftCollections-LICENSE.txt"
cp upstream/cmark-0.31.1/COPYING "$out/Licenses/cmark-COPYING"
cp AttributedPort/README.md "$out/README.md"
cp AttributedPort/UPSTREAM.sha256 "$out/upstream/SHA256SUMS"
(cd "$out/upstream" && sha256sum -c SHA256SUMS)
(cd "$out/Binaries" && sha256sum Foundation fixture > SHA256SUMS)
if [[ -f Evidence/current-outcome.md ]]; then cp Evidence/current-outcome.md "$out/Evidence/OUTCOME.md"; fi
(cd delivery && zip -qr "$package.zip" "$package" && unzip -tq "$package.zip")
