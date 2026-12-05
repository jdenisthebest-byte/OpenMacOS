#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source ../../toolchain.env
p="$PD_LAB/PureDarwin-App-Compatibility-0.9-Update/Source/Sources"
installed=/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
legacy=/usr/lib/libPDFoundationLegacy.dylib
stock="$PD_SDKROOT/frameworks/Foundation.framework/Versions/C/Foundation"
python3 "$p/rename-install-name.py" "$stock" foundation/libPDFoundationLegacy.dylib e41dfa4e4d421acccb57d938384ae6cf1c57fef2cbe1034be0062f47e75fe5eb "$installed" "$legacy"
"$LD64" -arch x86_64 -platform_version macos 13.3 13.3 -no_fixup_chains -headerpad 0x400 -syslibroot "$PD_SDKROOT" \
    -dylib -install_name "$installed" -compatibility_version 300.0.0 -current_version 5026.5.4 -o foundation/FoundationResources \
    -alias '_$s10Foundation3URLV14resourceValues7forKeysAA011URLResourceD0VShySo16NSURLResourceKeyaAISHAAyHCg_G_tKF' \
           '_$s10Foundation3URLV14resourceValues7forKeysAA011URLResourceD0VShySo16NSURLResourceKeyaG_tKF' \
    foundation/ResourcesOnly.o ${PD_KVO_ABI_OBJECT:-} "$PWD/foundation/libPDFoundationLegacy.dylib" \
    "$PD_SWIFT_LIBDIR/libswiftCore.dylib" "$PD_SDKROOT/usr/lib/libFoundation.dylib" -lobjc -lSystem
python3 "$p/append-reexport.py" foundation/FoundationResources foundation/FoundationWithLegacy "$(sha256sum foundation/FoundationResources|cut -d' ' -f1)" "$installed" "$legacy"
python3 "$p/append-reexport.py" foundation/FoundationWithLegacy foundation/FoundationWithScripting "$(sha256sum foundation/FoundationWithLegacy|cut -d' ' -f1)" "$installed" /usr/lib/libPDScripting.dylib
