# PureDarwin x86-64 process/file compatibility shim

This is a disposable-VM integration for the pinned unsigned PureDarwin
libSystem (stock SHA-256 below), not a patch to Apple macOS or a real
machine's boot installation.

The provider queues XNU's real descriptor-relative spawn action. It
does not use a path derived from the descriptor, change the parent's
working directory, or start the child outside the kernel's normal
spawn action ordering. Positioned vector I/O delegates to guest XNU's
preadv/pwritev system calls rather than several emulated scalar calls.

The build expects the stock unsigned guest binary under
`upstream/GuestLibSystem.B.dylib`. The checksum is
`56d3648bad11e09d281560fbcdcf61e79df7fe43fe2d6746184e6b3166109323`.
Use the pinned LLVM cross compiler, linker, and PureDarwin sysroot:
set `CLANG`, `LD64`, and `PD_SDKROOT`, then run
`./build-additive.sh`. It adds one reexport to a verified zero-filled
space in the stock header, keeps the original startup initializer and
all existing load-command ordinals, rejects signed input, and checks
that the original code/data is byte-for-byte unchanged. This produces
the guest's local patched file and a separate helper dylib; the stock
and patched system binaries are not redistributed in this checkpoint.

Run the fixtures only in the pinned VM. Revert the stock system file
if a different guest version fails to load. A passing fixture is not
a passing Ghostty terminal launch.
