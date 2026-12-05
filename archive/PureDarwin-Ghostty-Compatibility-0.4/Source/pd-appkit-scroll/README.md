# PureDarwin AppKit compatibility: scrolling and window grouping

This add-on produces the three native scrolling notification names and
reports actual changes to the existing clip view. Discrete wheel events
have an immediate begin/end pair. For phased scrolling, start/end track
the input event; these tests do not establish hardware touchpad or full
momentum behavior. The optional window-group implementation tracks native
window membership, ordering and visibility. It does not render a tab bar
or overview.

The patcher verifies the exact unsigned PureDarwin AppKit A build before
adding a re-export, preserving existing dependency ordinals and every
byte in the original code and data. Use the original AppKit A from your
disposable VM as `upstream/GuestAppKitA`; no system binary is supplied.
Read Apple's [NSScrollView API](https://developer.apple.com/documentation/appkit/nsscrollview)
for the public notification contract.
