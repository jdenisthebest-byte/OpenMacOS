# SwiftUI attributed text and local AppKit hosting

This is a compatibility checkpoint for the PureDarwin framework, not
Apple SwiftUI. Rebuilt sources can create styled text using real
Foundation attributes, rendered by an AppKit attributed label with
Unicode UTF-16 ranges. For native view integration, an
NSViewRepresentable mounts a real NSView, reuses the coordinator and
instance on stable positional updates, and dismantles when replaced or
when the host is explicitly closed. It does not implement the full
SwiftUI graph, private layout traits, all modifiers, or Apple's
rendering/font/scene behavior.

Same-position/same-type reuse is local to this host; there is no
promise that keyed identities survive arbitrary reorderings.
Build requires the PureDarwin Swift/Darwin SDK and the compatibility
Foundation and Combine established in the previous checkpoint.
