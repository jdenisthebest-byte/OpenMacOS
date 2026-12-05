"""Correct the four-register swiftcall result in the pinned x86_64 SwiftUI build."""

import hashlib


BUILD_SHA256 = "32340ea3d05bdb2ff1ee9bb0989fe1a7a19b549b960c5aef44deb3c610398624"
INSETS_INITIALIZER = 0xD540
INDIRECT_RESULT = bytes.fromhex(
    "55 48 89 e5 f2 0f 11 00 f2 0f 11 40 08 f2 0f 11 40 10 f2 0f 11 40 18 5d c3"
)
# The caller passes one Double in xmm0 and receives top, leading, bottom and trailing in xmm0–xmm3.
DIRECT_RESULT = bytes.fromhex("0f 28 c8 0f 28 d0 0f 28 d8 c3")


def repair_edge_insets(data):
    if hashlib.sha256(data).hexdigest() != BUILD_SHA256:
        raise ValueError("unexpected SwiftUI input for the EdgeInsets fix")
    end = INSETS_INITIALIZER + len(INDIRECT_RESULT)
    if data[INSETS_INITIALIZER:end] != INDIRECT_RESULT:
        raise ValueError("unexpected EdgeInsets initializer instructions")
    replacement = DIRECT_RESULT.ljust(len(INDIRECT_RESULT), b"\x90")
    return data[:INSETS_INITIALIZER] + replacement + data[end:]
