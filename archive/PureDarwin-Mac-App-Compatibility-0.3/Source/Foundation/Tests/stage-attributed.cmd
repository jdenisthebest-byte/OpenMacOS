rm /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
write pd-foundation-native/build-attributed/Foundation /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
set_inode_field /System/Library/Frameworks/Foundation.framework/Versions/C/Foundation mode 0100755
rm /opt/pd-probe/foundation-format-fixture
write pd-foundation-native/build-attributed/fixture /opt/pd-probe/foundation-format-fixture
set_inode_field /opt/pd-probe/foundation-format-fixture mode 0100755
