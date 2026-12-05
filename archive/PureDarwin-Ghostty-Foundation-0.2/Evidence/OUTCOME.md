# Verified PureDarwin result

- Cold boot: PureDarwin 26.5, build 25F74 (x86-64) reached the desktop,
  including its menu bar and dock. This does not mean Ghostty launched.
- Foundation fixture exited 0. Verified Unicode/Markdown, URL/file attributes,
  ICU dates, NSError, native NSDictionary/NSSet/NSNumber, undo actions,
  explicit KVO, and a keyed binary-plist Codable round trip with malformed
  input, wrong type and missing-key rejection.
- Original Intel Ghostty 1.4.0 SHA-256 was verified on the VM disk. It exits
  134 at the missing `NSKeyedUnarchiver.unarchivedObject(ofClass:from:)`
  before creating a terminal window. No shell command was run in Ghostty.
- Foundation audit: 18 unmatched required names among 273 direct Foundation
  chained rows; zero unmatched weak. This measures names, not other
  frameworks or behavior. SwiftUI is a separate remaining area.
- Binaries use PD_DATA_PORT, PD_ATTRIBUTED_PORT, PD_KVO_PORT, PD_ERROR_PORT,
  PD_STRING_PORT, PD_OBJECT_PORT, PD_UNDO_PORT, PD_URL_ABI and PD_ARCHIVE_PORT.
  Proof: archive-guest.log and archive-missing.tsv.
- Ghostty uses its typed object unarchiver to read remembered permission
  decisions. Do not substitute a permissive decoder or a fake permission
  result to get past the loader.
  https://github.com/ghostty-org/ghostty/blob/v1.4.0/macos/Sources/Helpers/PermissionRequest.swift
