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
if [[ -n "${2:-}" ]]; then
   dir=/System/Library/Frameworks/SwiftUI.framework/Versions/A
   printf 'rm %s/SwiftUI\nwrite %s %s/SwiftUI\nset_inode_field %s/SwiftUI mode 0100755\n' "$dir" "$2" "$dir" "$dir" >> "catch-up/$tag.debugfs"
fi
"$d" -w -f "catch-up/$tag.debugfs" "$root" > "catch-up/$tag-stage.log" 2>&1
if grep -qE '(File not found|Usage:|Invalid argument|Could not allocate)' "catch-up/$tag-stage.log"; then cat "catch-up/$tag-stage.log"; exit 2; fi
python3 catch-up/assemble-retest.py recovered-09-ghostty.img "$root" "$img"
