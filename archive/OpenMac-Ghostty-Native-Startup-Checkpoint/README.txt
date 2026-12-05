OpenMac Ghostty early app startup checkpoints
Original Intel Ghostty 1.4.0, SHA256 4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b.
Apply source on top of the December 5 Runtime Recovery source backup.
07 used the actual PureDarwin NIB reader and initialized the actual delegate.
08 moved past NSWorkspace.setIcon to a native surface/renderer startup and child process launch.
09 moved past the weak-map call in Ghostty, but its weak-map fixture failed (count retained
a temporary key snapshot until the autorelease pool ended). The candidate source corrects
that count behavior. The next app blocker reported was NSWindow.tab at original+0x944fc.
No Ghostty terminal, typed command or screenshot has been verified by these logs.
