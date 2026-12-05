write pd-swift-os/build-darwin/libswiftos.dylib /usr/lib/swift/libswiftos.dylib
set_inode_field /usr/lib/swift/libswiftos.dylib mode 0100755
write pd-swift-os/build-darwin/fixture /opt/pd-swift-appintents/swiftos-fixture
set_inode_field /opt/pd-swift-appintents/swiftos-fixture mode 0100755
write pd-swift-cg/build-darwin/libswiftCoreGraphics.dylib /usr/lib/swift/libswiftCoreGraphics.dylib
set_inode_field /usr/lib/swift/libswiftCoreGraphics.dylib mode 0100755
write pd-swift-cg/build-darwin/fixture /opt/pd-swift-appintents/swiftcg-fixture
set_inode_field /opt/pd-swift-appintents/swiftcg-fixture mode 0100755
rm /opt/pd-probe/run-probe
write pd-swift-os/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
