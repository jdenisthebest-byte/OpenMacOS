Ghostty 1.4.0 Intel against the SwiftUI 0.1 PureDarwin test image
SHA-256 (unmodified Ghostty program): 4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b

SwiftUI-missing-names.txt: all 661 unmatched import names, exact Mach-O spelling.
SwiftUI-missing-imports.tsv: same names, demangled, with strong/weak classification.
Earlier-framework-missing-imports.tsv: previous checkpoints still missing 24 AppIntents
names and 3 CoreTransferable names. Combine has no unmatched direct import names.
Imports-from-missing-provider-files.tsv: actual binds to directly imported libraries
whose files were missing from the staged filesystem when audited.
Direct-dependency-files.tsv: all direct load commands with offline file checks.
Loader-VM-Transcript.txt: what the VM actually did, separate from static findings.

First fatal loader error observed: /usr/lib/swift/libswiftSystem.dylib, image not
found (exit 134). The three direct System imports are FilePath.init(String),
FilePath.string.getter, and the FilePath type metadata accessor. The other
missing files are prospective blockers, not individually observed VM failures.
The SwiftUI provider exists in the test image, but its presence does not prove
that Ghostty can resolve all imports. Export-name matches do not certify ABI.
This is an audit of the Intel slice and staged image, not all transitive Mach-O
dependencies or all providers' available exports. Code included for reproduction
in the existing lab.
