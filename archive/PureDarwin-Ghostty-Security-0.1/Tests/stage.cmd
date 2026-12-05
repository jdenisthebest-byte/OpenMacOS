write pd-security-compat/build-darwin/libSecurityBase.dylib /usr/lib/libSecurityBase.dylib
set_inode_field /usr/lib/libSecurityBase.dylib mode 0100755
rm /System/Library/Frameworks/Security.framework/Versions/A/Security
write pd-security-compat/build-darwin/Security /System/Library/Frameworks/Security.framework/Versions/A/Security
set_inode_field /System/Library/Frameworks/Security.framework/Versions/A/Security mode 0100755
mkdir /opt/pd-probe/security-fixtures
write pd-security-compat/build-darwin/fixture /opt/pd-probe/security-fixture
set_inode_field /opt/pd-probe/security-fixture mode 0100755
write pd-security-compat/Tests/fixtures/payload.bin /opt/pd-probe/security-fixtures/payload.bin
write pd-security-compat/Tests/fixtures/public.pem /opt/pd-probe/security-fixtures/public.pem
write pd-security-compat/Tests/fixtures/signature.der /opt/pd-probe/security-fixtures/signature.der
write pd-security-compat/Tests/fixtures/tampered.bin /opt/pd-probe/security-fixtures/tampered.bin
write pd-security-compat/Tests/fixtures/wrong.pem /opt/pd-probe/security-fixtures/wrong.pem
rm /opt/pd-probe/run-probe
write pd-security-compat/Tests/guest-check.sh /opt/pd-probe/run-probe
set_inode_field /opt/pd-probe/run-probe mode 0100755
