write pd-swift-uttype/build-darwin/libswiftUniformTypeIdentifiers.dylib /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib
set_inode_field /usr/lib/swift/libswiftUniformTypeIdentifiers.dylib mode 0100755
write pd-swift-uttype/build-darwin/fixture /opt/pd-swift-appintents/uttype-fixture
set_inode_field /opt/pd-swift-appintents/uttype-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-swift-uttype/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
