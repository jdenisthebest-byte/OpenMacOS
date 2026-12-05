# App launch results

The original Intel slices were exercised in a disposable PureDarwin VM. A visible window counts as a verified launch. The guest was offline.

| App | Version | Observed result |
| --- | --- | --- |
| CotEditor | 7.1.2 | Loader stopped at StoreKit. |
| NetNewsWire | 7.2.1 | Loaded the local CloudKit layer and passed the URLComponents constructor. Foundation's directory-marked path append is the next missing symbol. |
| Speedtest by Ookla | 1.29 | Waiting for the original Mac App Store bundle. |
| MyGo Music | 0.1.25 | Passed the legacy file, trust and power-source imports. Startup stopped at `+[NSLocale autoupdatingCurrentLocale]`. |
| Ghostty | 1.4.0 | Passed the added SwiftUI stroke style and transaction exports. Startup stopped at `_BlurEffect` metadata. |
| Keka | 1.6.8 | Opened its ZIP and preferences windows. The bundled `keka7zz` tool produced a ZIP and extracted the original bytes. Some toolbar icons were missing. |
| IINA | 1.5.1 | Passed the Safari integration and Swift Network loader, then stopped at CoreImage. |
| Itsycal | 0.15.15 | Entered calendar UI initialization after EventKit, shortcuts and Foundation fixes. Stopped at the text field line-break setter. |
| Sloth | 3.6 | Opened its main window. Some icons were missing. |
| Telegram | 13.2.0 | Started the original release under dyld and stopped at CoreImage. |
| OmniFocus | 4.9.3 | Verified the developer signature on the Intel executable and metadata. Loader stopped at AVKit. |
| Microsoft Word | 16.114 | Extracted the official build 26101123 and attached the full app on a read-only disk. The launcher could not find its automounted path during this run. |

The native fixtures passed tests for local calendar reads, persisted search indexing, bzip2 and XAR archive round trips, the Foundation file APIs, CryptoKit known-answer vectors, Accelerate FFT and pixel conversion, and certificate-chain retrieval. The trust test accepted a locally trusted fixture and rejected both a mismatched hostname and an untrusted issuer. The package's clean-image install verified 44 file changes, and the installed image booted to the framebuffer compositor with fresh UEFI variables.
