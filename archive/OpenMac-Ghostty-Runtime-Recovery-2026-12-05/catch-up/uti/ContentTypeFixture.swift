import Foundation
import _FoundationCShims
import UniformTypeIdentifiers
import PDFilesFixture
import PDContentTypeOverlay

let filename = "/tmp/pd-content-type-check.png"
let key = NSURLResourceKey(rawValue: pd_content_type_key())
let withKey = try! URL(fileURLWithPath:filename).resourceValues(forKeys:[key])
let folder = try! URL(fileURLWithPath:"/tmp").resourceValues(forKeys:[key])
let noKey = try! URL(fileURLWithPath:filename).resourceValues(forKeys:[])
let valid = withKey.pdResolvedContentType?.identifier == "public.png" &&
    folder.pdResolvedContentType?.identifier == "public.folder" && noKey.pdResolvedContentType == nil
print("PD_UTI file=\(withKey.pdResolvedContentType?.identifier ?? "nil") folder=\(folder.pdResolvedContentType?.identifier ?? "nil") unrequested=\(noKey.pdResolvedContentType == nil)")
if !valid { pd_fixture_failure() }
print("PD_UTI_CONTENT_TYPE_PASS")
