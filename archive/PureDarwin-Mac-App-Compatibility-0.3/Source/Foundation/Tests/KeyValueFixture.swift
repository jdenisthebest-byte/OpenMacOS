import Foundation
#if PD_KVO_PORT
import PDKVO
#endif
#if PD_DATA_PORT
import _FoundationCShims
struct ProbeValue: Encodable {
    let message:Swift.String
    let counts:[Int]
    let data:Data
}
#endif
func has(_ s:String,_ q:String)->Bool { s.indices.contains { s[$0...].hasPrefix(q) } }
@main struct Fixture {
    static func main() {
        trace("Foundation fixture entered")
        let en = Locale(identifier:"en_US")
        let units: Swift.Duration.UnitsFormatStyle = .units(allowed:[.hours,.minutes,.seconds],width:.abbreviated)
        let a=(Swift.Duration.seconds(3661)).formatted(units.locale(en))
        print("PD_DURATION_EN \(a)")
        check(has(a,"1 hr") && has(a,"1 min") && has(a,"1 sec"))
        let fr=Swift.Duration.seconds(1.5).formatted(Swift.Duration.UnitsFormatStyle(allowedUnits:[.seconds],width:.narrow,fractionalPart:.show(length:1)).locale(.init(identifier:"fr_FR")))
        print("PD_DURATION_FR \(fr)")
        check(has(fr,"1,5"))
        let negative=Swift.Duration.seconds(-90).formatted(units.locale(en))
        check(negative.hasPrefix("-1 min"))
        let cap:Swift.Duration.UnitsFormatStyle = .units(allowed:[.hours,.minutes,.seconds],width:.abbreviated,maximumUnitCount:1)
        let rounded=Swift.Duration.seconds(3590).formatted(cap.locale(en))
        check(has(rounded,"60 min"))
        let fixed=UUID(uuidString:"00112233-4455-6677-8899-aabbccddeeff")!
        check(fixed.uuidString=="00112233-4455-6677-8899-AABBCCDDEEFF")
        check(UUID(uuidString:"00112233/4455-6677-8899-AABBCCDDEEFF")==nil)
        let generated=UUID()
        check(generated != fixed && UUID(uuidString:generated.uuidString)==generated)
        #if PD_DATA_PORT
        var bytes=Data((0..<80).map(UInt8.init))
        let snapshot=bytes
        bytes[10]=200
        check(snapshot[10]==10 && bytes[10]==200)
        check(snapshot==Data._unconditionallyBridgeFromObjectiveC(snapshot._bridgeToObjectiveC()))
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.sortedKeys]
        let payload=try! encoder.encode(ProbeValue(message:"café",counts:[1,2,3],data:Data([65,66,67])))
        let actual=Swift.String(decoding:payload,as:UTF8.self)
        print("PD_FOUNDATION_JSON \(actual)")
        check(actual=="{\"counts\":[1,2,3],\"data\":\"QUJD\",\"message\":\"café\"}")
        do { _=try encoder.encode(Double.infinity); preconditionFailure("nonfinite JSON was accepted") } catch {}
        let url=URL(fileURLWithPath:"/tmp/pd-foundation-encoding-probe.json")
        try! payload.write(to:url,options:NSDataWritingOptions(rawValue:1))
        check((try! Data(contentsOf:url))==payload)
        check(URL(string:"https://example.invalid/a?q=v#top")?.host == "example.invalid")
        let m=Measurement(value:120,unit:pd_seconds())
        check(m.converted(to:pd_minutes()).value==2)
        let event="café"
        let local:LocalizedStringResource="Open \(event) 100%"
        check(local.resolved()=="Open café 100%")
        check(" A\nB ".trimmingCharacters(in:.whitespacesAndNewlines)=="A\nB")
        check("a\nb\n".components(separatedBy:.newlines)==["a","b",""])
        let parts=URLComponents(url:URL(string:"https://example.invalid/a/b?q=v")!,resolvingAgainstBaseURL:false)
        check(parts?.path=="/a/b")
        let native = NSNotification(name:NSNotificationName(rawValue:Locale(identifier:"en_US")._bridgeToObjectiveC().localeIdentifier()!),object:nil,userInfo:nil)
        let notification=Notification._unconditionallyBridgeFromObjectiveC(native)
        check(notification.object == nil && notification.userInfo == nil)
        check(Swift.String(cString:pd_nsstring_utf8(notification.name.rawValue)!)=="en_US")
        print("PD_FOUNDATION_NOTIFICATION_PASS native NSNotification bridging")
        print("PD_FOUNDATION_DATA_JSON_MEASUREMENT_PASS Swift storage COW Codable native data URL file round-trip duration conversion")
        #if PD_ATTRIBUTED_PORT
        checkAttributed()
        #if PD_KVO_PORT
        #if PD_ERROR_PORT
        testErrorBridge()
        #endif
        testKVO()
        #endif
        #endif
        #endif
        print("PD_FOUNDATION_DURATION_UUID_PASS localized units rounding UUID round-trip")
    }
}

#if PD_ATTRIBUTED_PORT
enum TestMark: AttributedStringKey {
    typealias Value = Int
    static let name = "PDTestMark"
}
func checkAttributed() {
    trace("Start attributed graphemes")
    var text = AttributedString("A👩🏾‍💻éZ")
    let snapshot = text
    let start = text.index(text.startIndex, offsetByCharacters:1)
    let end = text.index(start, offsetByCharacters:2)
    check(Swift.String(text.characters[start..<end]) == "👩🏾‍💻é")
    text[start..<end][TestMark.self] = 7
    check(text[start..<end][TestMark.self] == 7 && snapshot[start..<end][TestMark.self] == nil)
    check(text.runs.count == 3)
    check(AttributedString(localized:"Open window").characters.count == 11)
    trace("Start CommonMark")
    let markdown = try! AttributedString(markdown: "# Title\n\n*one* **two** [link](page) `x`",
        options: .init(failurePolicy:.throwError,languageCode:"en"),
        baseURL: URL(string:"https://example.invalid/sub/index.html"))
    check(Swift.String(markdown.characters) == "Title\n\none two link x")
    typealias Keys = AttributeScopes.FoundationAttributes
    let traits = markdown.runs.compactMap { $0[Keys.InlinePresentationIntentAttribute.self] }
    check(traits.contains(.emphasized) && traits.contains(.stronglyEmphasized) && traits.contains(.code))
    let links = markdown.runs.compactMap { $0[Keys.LinkAttribute.self]?.absoluteString }
    trace("CommonMark links \(links)")
    check(links == ["https://example.invalid/sub/page"])
    let blocks = markdown.runs.compactMap { $0[Keys.PresentationIntentAttribute.self] }
    check(blocks.first?.components.first?.kind == .header(level:1))
    trace("Start resource values")
    let url = URL(fileURLWithPath:"/tmp/pd-foundation-encoding-probe.json")
    let keys = Set((0...2).map { NSURLResourceKey(rawValue:pd_resource_key(Int32($0))) })
    let resource = try! url.resourceValues(forKeys:keys)
    check(resource.isRegularFile == true && resource.isDirectory == false && resource.isExecutable == false)
    check(try! URL(fileURLWithPath:"/tmp").resourceValues(forKeys:keys).isDirectory == true)
    let remote = URL(string:"https://example.invalid/a%20b")!
    trace("URL path \(remote.path(percentEncoded:true)); decoded \(remote.path(percentEncoded:false))")
    check(remote.path(percentEncoded:true) == "/a%20b" && remote.path(percentEncoded:false) == "/a b")
    do { _ = try remote.resourceValues(forKeys:keys); preconditionFailure("non-file URL reported filesystem values") }
    catch URLResourceReadError.notFileURL {} catch { preconditionFailure("incorrect URL error") }
    trace("Start date formatting")
    let date = Date(timeIntervalSince1970: 100000)
    let display = date.formatted(date:.abbreviated,time:.omitted)
    check(!display.isEmpty && display != date.description)
    check(date.formatted(date:.omitted,time:.omitted).isEmpty)
    print("PD_FOUNDATION_URL_DATE_PASS file attributes; encoded URL path; localized date")
    print("PD_FOUNDATION_ATTRIBUTED_PASS Unicode graphemes, mutable runs, copy isolation, CommonMark style/link/header")
}
#endif

#if PD_KVO_PORT
final class Counter: NSObject {
    @objc dynamic var count: Int = 0
}
func testKVO() {
    let counter = Counter()!
    var seen = [(Int?,Int?)]()
    let token = counter.observe(\Counter.count,options:[.old,.new]) { obj,change in
        check(obj === counter)
        seen.append((change.oldValue,change.newValue))
    }
    // PureDarwin base Foundation does not auto-notify for the Swift setter.
    // Exercise actual native explicit will/did notification instead.
    "count".withCString { key in
        pd_kvo_prepare_mutation(counter,key); counter.count = 2; pd_kvo_finish_mutation(counter,key)
        pd_kvo_prepare_mutation(counter,key); counter.count = 4; pd_kvo_finish_mutation(counter,key)
    }
    token.invalidate()
    token.invalidate()
    "count".withCString { pd_kvo_prepare_mutation(counter,$0); counter.count = 9; pd_kvo_finish_mutation(counter,$0) }
    trace("KVO callbacks \(seen)")
    check(seen.count == 2 && seen[0].0 == 0 && seen[0].1 == 2 && seen[1].0 == 2 && seen[1].1 == 4)
    print("PD_FOUNDATION_KVO_PASS explicit Objective-C old/new observation and idempotent invalidation")
}
#endif

@_silgen_name("fflush") func flushAll(_ file: OpaquePointer?) -> Int32
func trace(_ text: String) { print(text); _ = flushAll(nil) }
func check(_ condition: @autoclosure () -> Bool, line: UInt = #line) {
    guard condition() else { trace("FAIL line \(line)"); preconditionFailure() }
}

#if PD_ERROR_PORT
enum FixtureError: LocalizedError {
    case broken
    var errorDescription: String? { "fixture error text" }
}
func testErrorBridge() {
    let error = _convertErrorToNSError(FixtureError.broken)
    let roundTrip = _convertNSErrorToError(error)
    check(_convertErrorToNSError(roundTrip) === error)
    check(roundTrip.localizedDescription == "fixture error text")
    check(FixtureError.broken.localizedDescription == "fixture error text")
    trace("PD_FOUNDATION_ERROR_BRIDGE_PASS NSError identity and localized error")
}
#endif
