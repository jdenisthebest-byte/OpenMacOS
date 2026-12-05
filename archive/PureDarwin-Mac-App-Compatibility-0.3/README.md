# PureDarwin Mac App Compatibility checkpoint 0.3

For the disposable x86-64 PureDarwin 26.5 / 25F74 engineering VM only. This
is not an installer, a hardware-tested system, or a complete macOS runtime.
No Ghostty binary, other vendor app, OS image, Apple SDK or patched stock
libSystem is included.

## Tested engineering changes

- PureDarwin reached the desktop. The original Intel Ghostty 1.4.0 was
  SHA-256 verified in the lab VM. A fixture or an export-name match is not
  proof that Ghostty opened a terminal.
- Foundation VM tests passed for Unicode/Markdown, secure decoding of
  permission-shaped records, native undo, binary keyed Codable archives,
  notification filtering/backpressure/cancellation, and connected run-loop timers.
- Process fixtures verified a real fd-relative spawn action on a renamed
  directory, parenting cwd unchanged, growth and bad-fd rejection. A case
  involving a newly duplicated fd in the same spawn action list was not
  verified. The vector I/O fixture verified native positioned reads/writes,
  preserved file offset, short EOF and bad-fd rejection. The helper is
  separate from the pinned unsigned libSystem. Rebuild the additive header
  change locally using Source/Spawn; the original initializer and code stay intact.
- Observation tracked-property/one-shot/nested callbacks passed. NetNewsWire's
  main and Account dependency each match 8/8 direct Observation import names.
  CotEditor matches 8/16; its newer async Observations API remains absent.
- CloudKit local record/zone/reference and offline no-account and write
  rejection passed. This does not implement iCloud sync.
- SQLite 3.51.2 created and reopened a file database and passed commit/rollback.
  RSDatabase matches 38/38 direct SQLite import names; FTS was not tested.
- Original NetNewsWire 7.2.1 advanced from missing CloudKit to CoreSpotlight;
  it did not open. CryptoKit and Network are missing in its linked dependency
  graph. Two static five-app audit snapshots are included.

Rebuild with the matching PureDarwin sysroot, LLVM, Swift 6.0.3 cross toolchain,
runtime libraries, and guest base binaries. These source folders retain recipes
that expect the original lab workspace layout. No Apple Silicon translation,
Microsoft app support or full Apple SwiftUI behavior is supplied.

## Latest Ghostty retest
Localized App Intents titles, displays, file references and typed entity
fields passed their fixtures. The original Ghostty loaded past the title
and entity-field errors, then exited 134 before opening a window at
`AppIntents.IntentParameter.DoubleControlStyle.stepper`. No terminal command
was run and there is no Ghostty screenshot. The App Intents export audit
matches 180 of 191 names; the Foundation-only audit has 5 unresolved strong
names. Neither numbers nor the separate SwiftUI sample prove ABI behavior.
Microsoft and other Reef app targets are deferred until Ghostty runs.
