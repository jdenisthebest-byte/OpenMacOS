# PureDarwin CoreTransferable: local data bridge

Supports a single typed DataRepresentation integrated with a local native
NSItemProvider; the provider evaluates the app-supplied encoder lazily,
copies bounded data, and delivers completion asynchronously. No external
pasteboard transport, proxy representations, compound builders, file
access/grants, or Apple sharing processes are supplied. File-backed data is
not automatically opened. The provider matches exact identifiers only;
its 16 MiB limit is enforced at the native boundary and Swift bridge. A
provider must call its completion; standalone task cancellation is not
wired into native progress. Only use these binaries together with their
matching local Foundation and UTI modules in a disposable PureDarwin VM.
