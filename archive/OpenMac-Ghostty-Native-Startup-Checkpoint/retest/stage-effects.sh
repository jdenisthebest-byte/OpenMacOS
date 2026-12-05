#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tag="${1:?}"
[[ "$tag" =~ ^[a-z0-9-]+$ ]]
root="catch-up/$tag.ext4"
img="catch-up/$tag.img"
[[ ! -e "$root" && ! -e "$img" ]]
b=$PWD/bins
export LD_LIBRARY_PATH="$b/usr/lib/x86_64-linux-gnu"
d="$b/usr/sbin/debugfs"
cp --reflink=auto --sparse=always retest.ext4 "$root"
awk '/^echo PD_GHOSTTY_STOCK_LAUNCH/ {print "/pd/effect-native"; print "echo \"PD_NATIVE_EXIT=$?\""} {print}' ghostty-retest.sh > "catch-up/$tag-launcher" 
cat > "catch-up/$tag.debugfs" <<CMDS
rm /pd/ghostty-retest.sh
write catch-up/$tag-launcher /pd/ghostty-retest.sh
write catch-up/SwiftUI/effect-native /pd/effect-native
set_inode_field /pd/effect-native mode 0100755
CMDS
if [[ "${tag}" == *drop* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/drop-native\necho "PD_DROP_NATIVE_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/drop-native /pd/drop-native\nset_inode_field /pd/drop-native mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *timeline* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/timeline-fixture\necho "PD_TIMELINE_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/timeline-fixture /pd/timeline-fixture\nset_inode_field /pd/timeline-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *transition* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/transition-fixture\necho "PD_TRANSITION_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/transition-fixture /pd/transition-fixture\nset_inode_field /pd/transition-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *renderer* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/image-renderer-fixture\necho "PD_IMAGE_RENDERER_EXIT=$?"\n/pd/keyboard-fixture\necho "PD_KEYBOARD_EXIT=$?"' "catch-up/$tag-launcher"
    for executable in image-renderer-fixture keyboard-fixture; do
        printf 'write catch-up/SwiftUI/build-recovered/%s /pd/%s\nset_inode_field /pd/%s mode 0100755\n' "$executable" "$executable" "$executable" >> "catch-up/$tag.debugfs"
    done
fi
if [[ "${tag}" == *textlayout* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/text-layout-fixture\necho "PD_TEXT_LAYOUT_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/text-layout-fixture /pd/text-layout-fixture\nset_inode_field /pd/text-layout-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *stacks* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/stack-fixture\necho "PD_STACK_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/stack-fixture /pd/stack-fixture\nset_inode_field /pd/stack-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *gradient* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/gradient-fixture\necho "PD_GRADIENT_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/gradient-fixture /pd/gradient-fixture\nset_inode_field /pd/gradient-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *submit* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/submit-fixture\necho "PD_SUBMIT_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/submit-fixture /pd/submit-fixture\nset_inode_field /pd/submit-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *accessibility* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/accessibility-fixture\necho "PD_AX_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/accessibility-fixture /pd/accessibility-fixture\nset_inode_field /pd/accessibility-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *safescroll* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/safe-scroll-fixture\necho "PD_SAFE_SCROLL_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/safe-scroll-fixture /pd/safe-scroll-fixture\nset_inode_field /pd/safe-scroll-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ -x catch-up/app-smoke-bin/window-query ]]; then
    printf 'write catch-up/app-smoke-bin/window-query /pd/ghostty-window-query\nset_inode_field /pd/ghostty-window-query mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *fixedoverlay* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/fixed-overlay-fixture\necho "PD_FIXED_OVERLAY_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/fixed-overlay-fixture /pd/fixed-overlay-fixture\nset_inode_field /pd/fixed-overlay-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *linelocale* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/line-locale-fixture\necho "PD_LINE_LOCALE_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/line-locale-fixture /pd/line-locale-fixture\nset_inode_field /pd/line-locale-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *viewgraph* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/view-graph-fixture\necho "PD_VIEW_GRAPH_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/view-graph-fixture /pd/view-graph-fixture\nset_inode_field /pd/view-graph-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *interaction* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/interaction-native\necho "PD_INTERACTION_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/interaction-native /pd/interaction-native\nset_inode_field /pd/interaction-native mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *popover* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/popover-native\necho "PD_POPOVER_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/popover-native /pd/popover-native\nset_inode_field /pd/popover-native mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *policies* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/policies-fixture\necho "PD_POLICIES_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/policies-fixture /pd/policies-fixture\nset_inode_field /pd/policies-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ "${tag}" == *fontappearance* ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/font-appearance-fixture\necho "PD_FONT_APPEARANCE_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/font-appearance-fixture /pd/font-appearance-fixture\nset_inode_field /pd/font-appearance-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ -n "${2:-}" ]]; then
   dir=/System/Library/Frameworks/SwiftUI.framework/Versions/A
   printf 'rm %s/SwiftUI\nwrite %s %s/SwiftUI\nset_inode_field %s/SwiftUI mode 0100755\n' "$dir" "$2" "$dir" "$dir" >> "catch-up/$tag.debugfs"
fi
if [[ ${PD_DISPATCH_OVERLAY:-0} == 1 ]]; then
    disp=/usr/lib/swift
    printf 'rm %s/libswiftDispatch.dylib\nwrite catch-up/dispatch/libswiftDispatch.dylib %s/libswiftDispatch.dylib\nset_inode_field %s/libswiftDispatch.dylib mode 0100755\nwrite catch-up/dispatch/libswiftDispatchPD.dylib %s/libswiftDispatchPD.dylib\nset_inode_field %s/libswiftDispatchPD.dylib mode 0100755\n' "$disp" "$disp" "$disp" "$disp" "$disp" >> "catch-up/$tag.debugfs"
    for fixture in scheduler-fixture work-item-fixture; do
        [[ -x "catch-up/dispatch/$fixture" ]] || continue
        sed -i "/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/$fixture\\necho \"PD_$fixture=\$?\"" "catch-up/$tag-launcher"
        printf 'write catch-up/dispatch/%s /pd/%s\nset_inode_field /pd/%s mode 0100755\n' "$fixture" "$fixture" "$fixture" >> "catch-up/$tag.debugfs"
    done
fi
if [[ ${PD_SCRIPTING_UTI_OVERLAY:-0} == 1 ]]; then
    cat >> "catch-up/$tag.debugfs" <<'CMDS'
rm /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
write catch-up/uti/foundation/FoundationWithScripting /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
set_inode_field /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation mode 0100755
write catch-up/uti/foundation/libPDFoundationLegacy.dylib /usr/lib/libPDFoundationLegacy.dylib
set_inode_field /usr/lib/libPDFoundationLegacy.dylib mode 0100755
write catch-up/scripting/libPDScripting.dylib /usr/lib/libPDScripting.dylib
set_inode_field /usr/lib/libPDScripting.dylib mode 0100755
rm /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
write catch-up/uti/libswiftUniformTypeIdentifiers.dylib /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
set_inode_field /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib mode 0100755
write catch-up/uti/libPDUTIBase.dylib /usr/lib/swift/libPDUTIBase.dylib
set_inode_field /usr/lib/swift/libPDUTIBase.dylib mode 0100755
write catch-up/scripting/scripting-fixture /pd/scripting-fixture
set_inode_field /pd/scripting-fixture mode 0100755
write catch-up/uti/content-type-fixture /pd/content-type-fixture
set_inode_field /pd/content-type-fixture mode 0100755
CMDS
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/scripting-fixture\necho "PD_SCRIPTING_EXIT=$?"\ntouch /tmp/pd-content-type-check.png\n/pd/content-type-fixture\necho "PD_UTI_EXIT=$?"' "catch-up/$tag-launcher"
fi
if [[ ${PD_STATE_POPOVER_OVERLAY:-0} == 1 ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/state-popover-fixture\necho "PD_STATE_POPOVER_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/SwiftUI/build-recovered/state-popover-fixture /pd/state-popover-fixture\nset_inode_field /pd/state-popover-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ ${PD_APPKIT_NIB_OVERLAY:-0} == 1 ]]; then
    cat >> "catch-up/$tag.debugfs" <<'CMDS'
rm /System/Library/Frameworks/AppKit.framework/Versions/A/AppKit
write catch-up/appkit-nib/AppKit /System/Library/Frameworks/AppKit.framework/Versions/A/AppKit
set_inode_field /System/Library/Frameworks/AppKit.framework/Versions/A/AppKit mode 0100755
write catch-up/appkit-nib/libPDGhosttyNib.dylib /usr/lib/libPDGhosttyNib.dylib
set_inode_field /usr/lib/libPDGhosttyNib.dylib mode 0100755
CMDS
fi
if [[ ${PD_STARTUP_SAMPLE_OVERLAY:-0} == 1 ]]; then
    sed -i '/sleep 1/{ /sleep 1/i    if [[ -n "$pid" ]] && (( i==7 || i==20 || i==37 )); then echo "PD_SAMPLE_AT=$i"; /pd/startup-sample "$pid"; fi
    }' "catch-up/$tag-launcher"
    printf 'write catch-up/startup-probe/sample /pd/startup-sample\nset_inode_field /pd/startup-sample mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ ${PD_WEAKMAP_OVERLAY:-0} == 1 ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/weak-map-fixture\necho "PD_WEAK_MAP_EXIT=$?"' "catch-up/$tag-launcher"
    cat >> "catch-up/$tag.debugfs" <<'CMDS'
rm /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
write catch-up/uti/foundation/FoundationWithWeakMap /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
set_inode_field /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation mode 0100755
write catch-up/scripting/weakmap/libPDWeakMap.dylib /usr/lib/libPDWeakMap.dylib
set_inode_field /usr/lib/libPDWeakMap.dylib mode 0100755
write catch-up/scripting/weakmap/weak-map-fixture /pd/weak-map-fixture
set_inode_field /pd/weak-map-fixture mode 0100755
CMDS
fi
if [[ ${PD_WINDOW_METADATA_OVERLAY:-0} == 1 ]]; then
    sed -i '/^echo PD_GHOSTTY_STOCK_LAUNCH/i /pd/window-metadata-fixture\necho "PD_WINDOW_METADATA_EXIT=$?"' "catch-up/$tag-launcher"
    printf 'write catch-up/appkit-nib/window-metadata-fixture /pd/window-metadata-fixture\nset_inode_field /pd/window-metadata-fixture mode 0100755\n' >> "catch-up/$tag.debugfs"
fi
if [[ ${PD_GHOSTTY_DIRECT_SHELL_TEST:-0} == 1 ]]; then
    sed -i 's|/Applications/Ghostty.app/Contents/MacOS/ghostty \&$|/Applications/Ghostty.app/Contents/MacOS/ghostty --command=direct:/bin/zsh --shell-integration=none \&|' "catch-up/$tag-launcher"
fi
"$d" -w -f "catch-up/$tag.debugfs" "$root" > "catch-up/$tag-stage.log" 2>&1
if grep -qE '(File not found|Usage:|Invalid argument|Could not allocate)' "catch-up/$tag-stage.log"; then cat "catch-up/$tag-stage.log"; exit 2; fi
python3 catch-up/assemble-retest.py recovered-09-ghostty.img "$root" "$img"
