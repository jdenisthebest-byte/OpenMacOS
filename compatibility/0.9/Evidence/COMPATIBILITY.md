# PureDarwin VM results

The AMD EPYC-Rome QEMU guest was offline. Eleven original Intel builds were available and attempted. A visible application window counts as a verified launch.

| App | Exact version | Latest result on 0.9 |
| --- | --- | --- |
| CotEditor | 7.1.2 | Loader stops at StoreKit. |
| NetNewsWire | 7.2.1 | Loaded the local CloudKit layer and passed the URL components and path fixes. Stops at Foundation's `Data.range(of:options:in:)`. |
| Speedtest by Ookla | 1.29 | Waiting for the original Mac App Store bundle. |
| MyGo Music | 0.1.25 | Reached the launch delegate. The installed block runtime crashes while copying a callback. The source patch passed a host test and requires a runtime rebuild. |
| Ghostty | 1.4.0 | Passed the added SwiftUI stroke style and transaction exports. Stops at `_BlurEffect` metadata. |
| Keka | 1.6.8 | Opened ZIP and preferences windows. Its bundled archive program compressed and extracted the original bytes. The open-document workflow has no verified output yet, and some toolbar icons are missing. |
| IINA | 1.5.1 | Passed the CoreImage and Expat loads. Stops at a CoreVideo chroma-location constant required by FFmpeg. |
| Itsycal | 0.15.15 | The launch delegate started, and a native fixture read its named color from the original asset catalog. The calendar stops at `NSDateFormatter.shortMonthSymbols`. |
| Sloth | 3.6 | Opened its main window and stayed up for the test. Some icons were missing. |
| Telegram | 13.2.0 | Passed the CoreImage load. Stops at SceneKit. |
| OmniFocus | 4.9.3 | Verified the developer signature on the Intel executable and metadata. Stops at AVKit. |
| Microsoft Word | 16.114 | The full Microsoft build 26101123 mounted and reached the loader. Passed the ExceptionHandling load and stops at Quartz. |

The native fixtures verified local calendar reads, persisted search indexing, URL handling, file reads, bzip2 and XAR archive round trips, CryptoKit vectors, FFT, image cropping and scaling, named colors, and XML parsing. The trust fixture retrieved a verified chain and rejected a mismatched hostname and an untrusted issuer. The update verified 47 file changes on the pinned 0.5 image and booted to the framebuffer compositor with fresh firmware state.
