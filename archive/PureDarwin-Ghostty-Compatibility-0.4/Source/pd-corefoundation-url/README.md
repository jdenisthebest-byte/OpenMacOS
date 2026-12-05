# PureDarwin CoreFoundation URL resource keys

The add-on supplies the correct CFString resources for the three
missing URL resource names. It does not guess a file's content type,
change launch policy, open a file, or bypass Ghostty's untrusted-link
checks. The separate Foundation fixture checks that a request including
content type continues to fail closed until a reliable classifier exists.
Directory, regular-file and executable properties already use native
filesystem checks when requested independently.

The patcher requires the original, exact unsigned PureDarwin wrapper
`upstream/GuestCoreFoundation`; it preserves code/data and adds one
re-export. The helper's intentionally short install path `/pd/ur`
fits the wrapper's 32 bytes of unused header space. Use only the VM.
