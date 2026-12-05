mkdir /System/Library/Frameworks/SwiftUI.framework
mkdir /System/Library/Frameworks/SwiftUI.framework/Versions
mkdir /System/Library/Frameworks/SwiftUI.framework/Versions/A
write pd-swiftui-native/build-darwin/SwiftUI /System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI
set_inode_field /System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI mode 0100755
write pd-swiftui-native/build-darwin/fixture /opt/pd-swift-appintents/swiftui-fixture
set_inode_field /opt/pd-swift-appintents/swiftui-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-swiftui-native/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
