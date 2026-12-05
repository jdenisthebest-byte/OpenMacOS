# PureDarwin Foundation text compatibility

This is a compatibility module for the disposable PureDarwin 26.5 x86-64 lab.
It is not Apple's Foundation and is not an OS update or a Ghostty port.

- The character collections, indices, storage, slicing and attribute runs use
  the Swift Foundation 6.0.3 source and Swift Collections 1.1.4 rope.
- CommonMark uses cmark 0.31.1. The adapter records emphasis, code, links and
  supported block roles, ignores raw HTML, and does not fetch link targets.
  Apple-specific extended attributes, source positions, exact layout
  whitespace behavior, and other Apple Markdown features are not implemented.
- The URL and Date additions use the guest's URL implementation, actual
  filesystem metadata, and ICU date formatting. The overlay uses the Swift
  Foundation types; matching Swift symbol names do not prove compatibility
  with every inlined application call or every mixed Foundation runtime.
- Replacing Foundation is a lab operation. The staged library reexports the
  existing compatibility wrapper and preserves the base guest libraries.
  Do not apply this to a host system or the Acer's installed OS.

## Rebuild

Use Swift 6.0.3 targeting Darwin x86-64, the matching Swift Darwin resources,
LLVM's Mach-O linker and the PureDarwin lab sysroot. The build's environment
variables are `SWIFTC`, `SWIFT_DARWIN_RESOURCES`, `PD_SDKROOT`,
`PD_SWIFT_LIBDIR`, `CLANG`, and `LD64`. Supply the two unmodified base
inputs `upstream/GuestFoundation` and `upstream/GuestSwiftFoundation`
from the same installed lab image; they are not redistributed here.

Verify and unpack the tarballs inside `upstream/`, then run:

```sh
PD_OUTPUT="$PWD/build-attributed" PD_DATA_PORT=1 PD_ATTRIBUTED_PORT=1 \
  PD_FIXTURE=Tests/NotificationFixture.swift ./build-darwin.sh
```

The exact Ghostty 1.4.0 (Intel) executable tested was unchanged.
SHA-256: `4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b`.
It is not included. A Foundation fixture passing does not mean Ghostty
can open a window or start a shell. Read the included VM log for the
actual launch result.

## Additional adapters

Build the newer compatibility fixture with
`PD_KVO_PORT=1 PD_ERROR_PORT=1 PD_STRING_PORT=1 PD_URL_ABI=1` and
`PD_FIXTURE=Tests/StringFixture.swift`. The key-value bridge is tested for
explicit Objective-C will/did notifications; automatic notifications from
changing a dynamically dispatched Swift property were not demonstrated.
`PD_OBJECT_PORT=1` additionally enables the Foundation collection and number
bridges; the OUTCOME file states whether that flag was used for the shipped
binary.

Audit numbers are exact-name matches under the tested loader providers.
They do not assert matching runtime data layouts or launchability.

`PD_UNDO_PORT=1` adds the typed Swift callback to the native undo stack.
On Objective-C targets the registered target remains the original object
so removal by that target can work. A Swift-only target can require a
proxy; removing those actions by the original target hasn't been tested.

Upstream sources:
[Swift Foundation 6.0.3](https://github.com/swiftlang/swift-foundation/tree/swift-6.0.3-RELEASE),
[Swift Collections 1.1.4](https://github.com/apple/swift-collections/tree/1.1.4),
and [cmark 0.31.1](https://github.com/commonmark/cmark/tree/0.31.1).

`PD_ARCHIVE_PORT=1` enables the upstream Swift Foundation binary property list
encoder/decoder and scoped keyed Codable bytes. XML and OpenStep plists are
rejected by this port. The VM verified an actual keyed, nested Codable
round trip, Unicode, dates, bytes, malformed input, wrong type and missing
key. Interchange with Apple's archives was not tested. This does not
implement general secure decoding of Objective-C object graphs.
