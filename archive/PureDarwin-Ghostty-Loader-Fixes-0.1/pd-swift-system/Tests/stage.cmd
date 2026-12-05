write pd-swift-system/build-darwin/libswiftSystem.dylib /usr/lib/swift/libswiftSystem.dylib
set_inode_field /usr/lib/swift/libswiftSystem.dylib mode 0100755
write pd-swift-system/build-darwin/fixture /opt/pd-swift-appintents/system-fixture
set_inode_field /opt/pd-swift-appintents/system-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-swift-system/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
