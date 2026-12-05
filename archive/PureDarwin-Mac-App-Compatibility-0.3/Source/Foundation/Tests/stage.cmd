write pd-foundation-native/build-darwin/libPDFoundationBase.dylib /usr/lib/libPDFoundationBase.dylib
set_inode_field /usr/lib/libPDFoundationBase.dylib mode 0100755
rm /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
write pd-foundation-native/build-darwin/Foundation /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
set_inode_field /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation mode 0100755
write pd-foundation-native/build-darwin/fixture /opt/pd-probe/foundation-format-fixture
set_inode_field /opt/pd-probe/foundation-format-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-foundation-native/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
