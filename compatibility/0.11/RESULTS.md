# OpenMac 0.11 priority app results

The VM booted Darwin 25.5.0 on an x86_64 AMD CPU model. Testing used the original Intel vendor executables and a disposable profile for each browser. The broader 62-target catalog is in `OpenMac-0.10-app-matrix.md`.

| App | Verified in the VM | Remaining work |
| --- | --- | --- |
| Claude Code 2.1.330 | Printed its version. The `Read` tool opened a generated project file and returned its contents to a loopback API fixture in repeated runs. | Live Anthropic sign-in and remote model responses are untested. |
| Firefox 161.0 | Drew its window, loaded the local HTTP fixture after the address was entered from the VM keyboard, and displayed the JavaScript result `42`. | Automated navigation and headless capture still need work. Public websites and accelerated graphics are unverified. |
| Ghostty 1.4.0 | Initialized the native app delegate, created its Metal renderer and started a shell on a real pseudoterminal. The EdgeInsets ABI regression test passed. | The default title bar requests a missing SwiftUI trait conformance. With reduced decorations, the sampled main thread was waiting in the allocator while SwiftUI constructed a view. A usable terminal window remains unverified. |
| Microsoft Word 16.114 (26101123) | The unchanged app moved past the Quartz and AVFAudio framework lookups. PDFKit rendered a known PDF in its own native fixture. | Word currently stops at CallKit. Photos, PhotosUI and Speech are also direct dependencies, and document editing and activation are unverified. |
| Chromium 161.0.8202.0 | The unchanged app moved past the sandbox library, Quartz, OpenDirectory and AVFAudio lookups. A kernel sandbox fixture and a local user-record lookup passed. | The loader currently stops at CryptoTokenKit. The full Chromium sandbox policy and browser rendering remain unverified. |

## Shared runtime checks

- The AppKit fixture verified that a window retains independent tab metadata. The weak-map fixture verified that released keys disappear.
- The menu fixture verified a real shortcut preference, copy semantics for identifiers, and clearing the stored identifier.
- The PDF fixture loaded a document, checked its page bounds, retained the page after releasing the document, and verified the drawn pixels. The AVFAudio fixture verified the underlying text and rate APIs.
- The kernel sandbox fixture allowed access to a control file and refused access to the protected file. An unsupported policy returned an error. The OpenDirectory fixture returned the existing local account and reported an error for unsupported certificate identity data.
- The x86_64 EdgeInsets fixture verified the four register values used by the original Ghostty caller.

The runtime preserves the normal browser sandbox configuration. Laptop boot, MT7902 Wi-Fi and Bluetooth, and GPU performance remain unverified on the Acer.
