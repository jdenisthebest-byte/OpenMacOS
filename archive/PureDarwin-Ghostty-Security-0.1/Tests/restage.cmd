rm /System/Library/Frameworks/Security.framework/Versions/A/Security
write pd-security-compat/build-darwin/Security /System/Library/Frameworks/Security.framework/Versions/A/Security
set_inode_field /System/Library/Frameworks/Security.framework/Versions/A/Security mode 0100755
rm /opt/pd-probe/security-fixture
write pd-security-compat/build-darwin/fixture /opt/pd-probe/security-fixture
set_inode_field /opt/pd-probe/security-fixture mode 0100755
