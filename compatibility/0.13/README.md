# Chrome and Word launch tests

This overlay extends the OpenMac 0.12 Intel VM. It adds desktop framework exports, the DNS resolver accessor, a Swift PhotosUI adapter and the open-source Swift RegexBuilder runtime.

| App | Verified launch progress | Current blocker |
| --- | --- | --- |
| Google Chrome for Testing 158.0.8127.107 | Passes the CoreBluetooth and DNS resolver loader errors seen in earlier runs | CoreMedia lacks `CMAudioFormatDescriptionGetStreamBasicDescription` |
| Microsoft Word 16.115.3 | Passes the Photos and PhotosUI library lookups | A bundled Office library requires MetricKit |

Neither app has shown a window on this overlay. Native tests verify Bluetooth UUIDs, unavailable photo and speech services, CoreML array storage, caption defaults and DNS addresses returned by the existing resolver. [Serial test output](evidence/launch-probes.txt)

## Run the tests

Start with a staged OpenMac 0.12 image. Extract the [0.13 test overlay](../../builds/OpenMac-0.13-Test-Overlay.zip), then prepare the app and test inputs with the original Chrome and Word bundles. [0.12 VM setup](../0.12/)

```bash
cp -a OpenMac-0.13-Test-Overlay/fixtures/. test-inputs/
python3 compatibility/0.11/stage-vm.py openmac-0.12.img chrome-word-lab \
    --fixtures test-inputs --runtime OpenMac-0.13-Test-Overlay/overlay
bash compatibility/0.11/run-vm.sh / chrome-word-lab
```

The overlay installer verifies the original `libSystem.B.dylib` before adding the resolver re-export. Vendor apps are separate local test inputs. [Chrome for Testing downloads](https://googlechromelabs.github.io/chrome-for-testing/) · [Microsoft Word builds](https://learn.microsoft.com/en-us/officeupdates/update-history-office-for-mac)

## Build from source

Use Clang and ld64.lld 19, the PureDarwin headers and libraries extracted from the matching 0.12 build, and Swift 6.0.3 with its Darwin resources. The resolver adapter uses the Darwin resolver ABI declared by Apple's open-source libresolv headers. The Swift toolchain supplies the unmodified open-source RegexBuilder binary.

```bash
bash compatibility/0.13/build-overlay.sh clang-19 ld64.lld-19 swift-frontend \
    "$PUREDARWIN_SDK" "$SWIFT_DARWIN_RESOURCES" "$LIBRESOLV_HEADERS" provider-build
```

The resolver headers directory includes `resolv.h`, `arpa/nameser.h` and `arpa/nameser_compat.h`. The Darwin resources directory includes `macosx/libswiftRegexBuilder.dylib` from Swift 6.0.3. [Apple libresolv source](https://github.com/apple-oss-distributions/libresolv) · [Swift releases](https://www.swift.org/install/macos/)
