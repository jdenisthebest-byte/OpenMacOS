#!/bin/bash
set -euo pipefail
source work/swift-env.sh
base="$PWD/work/swift-build/pd-foundation-native"
combine="$PWD/work/swift-build/pd-combine-v01"
out="$PWD/work/build"
mkdir -p "$out/swift-addons"
target=( -target x86_64-apple-macosx13.3 -sdk "$PD_SDKROOT" -resource-dir "$SWIFT_DARWIN_RESOURCES"
    -Xcc -isystem -Xcc "$("$CLANG" -print-resource-dir)/include"
    -Xcc -DPD_OBJECT_SWIFT_IMPORTS -Xcc -DPD_UNDO_SWIFT_IMPORTS -Xcc -DPD_ARCHIVE_SWIFT_IMPORTS
    -Xcc -DPD_PUBLISHERS_SWIFT_IMPORT -I "$base/Sources" -I "$base/DataPort" -I "$base/AttributedPort"
    -I "$base/build-combined" -I "$base/build-combined/cmark" -I "$combine/build-darwin"
    -I "$combine/build-source/COpenCombineHelpers" -module-cache-path "$out/cache-swift" )
link=( "$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains
    -syslibroot "$PD_SDKROOT" -L"$PD_SDKROOT/usr/lib" -lSystem
    "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SWIFT_LIBDIR/libswift_Concurrency.dylib"
    "$PD_SDKROOT/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation" )
compile_and_link() {
    name="$1"
    shift
    "$SWIFTC" "${target[@]}" -swift-version 5 -O -enable-library-evolution -whole-module-optimization \
        -module-name "$name" -parse-as-library -emit-module -emit-module-path "$out/swift-addons/$name.swiftmodule" \
        -emit-object -o "$out/swift-addons/$name.o" "$@"
    "${link[@]}" -dylib -install_name "/System/Library/Frameworks/$name.framework/Versions/A/$name" \
        -compatibility_version 1 -current_version 1 "$out/swift-addons/$name.o" \
        -lobjc "$PD_SDKROOT/usr/lib/libcurl.4.dylib" -o "$out/runtime/$name"
}
if [[ "${1:-}" == network ]]; then
    bridge="$PWD/project/Sources/NetworkBridge"
    "$CLANG" -target x86_64-apple-macosx13.3 -isysroot "$PD_SDKROOT" -O2 -fblocks -c "$bridge/NetworkBridge.m" -o "$out/NetworkBridge.o"
    link+=("$out/NetworkBridge.o")
    compile_and_link Network -I "$bridge" project/Sources/Network.swift
    exit 0
fi
if [[ "${1:-}" == support ]]; then
    compile_and_link DeveloperToolsSupport -I "$PWD/project/Sources/BundleTypes" project/Sources/DeveloperToolsSupport.swift
    exit 0
fi
s="$PWD/work/swift-crypto/Sources/Crypto"
port="$out/swift-addons/crypto-source"
mkdir -p "$port"
files=(Digests/{Digests,Digest,HashFunctions,HashFunctions_SHA2}.swift Insecure/{Insecure,Insecure_HashFunctions}.swift
    'Keys/Symmetric/SymmetricKeys.swift' 'Message Authentication Codes/HMAC/HMAC.swift'
    'Message Authentication Codes/MACFunctions.swift' 'Message Authentication Codes/MessageAuthenticationCode.swift'
    Util/{SecureBytes,PrettyBytes,SafeCompare,Zeroization}.swift CryptoKitErrors.swift)
for file in "${files[@]}"; do
    sed 's/Crypto\./CryptoKit./g' "$s/$file" > "$port/${file##*/}"
done
sed -i 's/memcpy(\&array, hashBytes.baseAddress!, hashBytes.count)/array.withUnsafeMutableBytes { target in target.baseAddress!.copyMemory(from: hashBytes.baseAddress!, byteCount: hashBytes.count) }/' "$port/HMAC.swift"
sed -i 's/String(bytes: [^,]*, encoding: .utf8)!/String(decoding: hexChars, as: UTF8.self)/; s/hexString.lowercased().data(using: String.Encoding.utf8)!/hexString.lowercased().utf8/; s/hexString.data(using: String.Encoding.utf8)!/hexString.utf8/' "$port/PrettyBytes.swift"
compile_and_link CryptoKit -DCRYPTO_IN_SWIFTPM -DCRYPTO_IN_SWIFTPM_FORCE_BUILD_API \
    -I "$PWD/project/Sources/CryptoPort" "$port/"*.swift project/Sources/CryptoPort/OpenSSLBridge.swift
