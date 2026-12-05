write pd-swift-regex/build-darwin/libswift_StringProcessing.dylib /usr/lib/swift/libswift_StringProcessing.dylib
set_inode_field /usr/lib/swift/libswift_StringProcessing.dylib mode 0100755
write pd-swift-regex/build-darwin/fixture /opt/pd-swift-appintents/regex-fixture
set_inode_field /opt/pd-swift-appintents/regex-fixture mode 0100755
write pd-swift-appkit/build-darwin/libswiftAppKit.dylib /usr/lib/swift/libswiftAppKit.dylib
set_inode_field /usr/lib/swift/libswiftAppKit.dylib mode 0100755
write pd-swift-appkit/build-darwin/fixture /opt/pd-swift-appintents/swiftappkit-fixture
set_inode_field /opt/pd-swift-appintents/swiftappkit-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-swift-regex/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
