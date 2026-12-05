import Foundation
#if PD_PUBLISHERS_PORT
import Combine
#endif
import _FoundationCShims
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
        #if PD_STRING_PORT
        testStringBridge()
        #if PD_OBJECT_PORT
        testObjectBridges()
        #if PD_UNDO_PORT
        testUndoBridge()
        #if PD_ARCHIVE_PORT
        testArchiveBridge()
        #if PD_SECURE_PORT
        let secure=pd_test_secure_native()
        trace("PD_SECURE_ARCHIVE_RESULT \(secure)")
        check(secure==0)
        trace("PD_SECURE_ARCHIVE_PASS stock permission records, exact class, strict booleans, rejected wrong and nested objects")
        #endif
        #endif
        #endif
        #endif
        #endif
        #endif
        testKVO()
        #endif
        #endif
        #endif
        #if PD_PUBLISHERS_PORT
        testPublishers()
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
    let contentTypeKey = NSURLResourceKey(rawValue:pd_resource_key(3))
    do {
        _ = try url.resourceValues(forKeys:keys.union([contentTypeKey]))
        preconditionFailure("Incomplete file classification must not report success")
    } catch URLResourceReadError.unsupportedKey {
        trace("PD_FOUNDATION_CONTENT_TYPE_FAIL_CLOSED_PASS")
    } catch { preconditionFailure("Incorrect content type error") }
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

#if PD_STRING_PORT
func testStringBridge() {
    check(Swift.String(data:Data([65,0,66]),encoding:.utf8) == "A\0B")
    check(Swift.String(data:Data([0xff]),encoding:.utf8) == nil)
    check(Swift.String(format:"%d—%.1f",42,3.5) == "42—3.5")
    check("FoO".caseInsensitiveCompare("foo") == .orderedSame)
    check("one TWO tWo".replacingOccurrences(of:"two",with:"3",options:NSStringCompareOptions(rawValue:1)) == "one 3 3")
    let characters="a😀b"
    let bounds=Range(NSRange(location:1,length:2),in:characters)
    check(bounds.map{Swift.String(characters[$0])} == "😀")
    check(Range(NSRange(location:2,length:1),in:characters) == nil)
    trace("PD_FOUNDATION_STRING_BRIDGE_PASS UTF-8 data, embedded NUL, formatting, UTF-16 ranges")
}
#endif

#if PD_OBJECT_PORT
func testObjectBridges() {
    trace("Start NSDictionary bridge")
    let values = ["uno":1,"dos":2,"café":3]
    let native = values._bridgeToObjectiveC()
    var recovered: [String:Int]?
    check(Dictionary._conditionallyBridgeFromObjectiveC(native,result:&recovered) && recovered == values)
    var incompatible: [Int:String]?
    check(!Dictionary._conditionallyBridgeFromObjectiveC(native,result:&incompatible) && incompatible == nil)
    trace("Start NSSet bridge")
    let tags: Set<String> = ["café","two"]
    check(Set<String>._unconditionallyBridgeFromObjectiveC(tags._bridgeToObjectiveC()) == tags)
    trace("Start NSNumber exact integer bridge")
    check(Int._unconditionallyBridgeFromObjectiveC(Int.min._bridgeToObjectiveC()) == Int.min)
    check(Int._unconditionallyBridgeFromObjectiveC(true._bridgeToObjectiveC()) == 1)
    trace("PD_FOUNDATION_OBJECT_BRIDGE_PASS NSDictionary/NSSet Unicode round-trip, NSNumber bounds and incompatible keys")
}
#endif

#if PD_UNDO_PORT
func testUndoBridge() {
    let target = Counter()!
    trace("Start native undo")
    let undo = NSUndoManager()!
    target.count = 5
    undo.beginUndoGrouping()
    undo.registerUndo(withTarget:target) { obj in obj.count = 2 }
    undo.endUndoGrouping()
    check(undo.canUndo() != 0)
    undo.undo()
    check(target.count == 2)
    undo.beginUndoGrouping()
    undo.registerUndo(withTarget:target) { obj in obj.count = 9 }
    undo.endUndoGrouping()
    undo.removeAllActions(withTarget: target)
    check(undo.canUndo() == 0)
    trace("PD_FOUNDATION_UNDO_PASS native stack, Swift callback, remove actions by original target")
}
#endif

#if PD_ARCHIVE_PORT
struct KeyedProbe: Codable, Equatable {
    let text: String
    let nested: [String:[Int]]
    let data: Data
    let boolean: Bool
    let date: Date
}
func testArchiveBridge() {
    trace("Start Foundation keyed Codable archive")
    let value=KeyedProbe(text:"café 😀",nested:["a":[-1,0,808]],data:Data([3,1,4,0]),boolean:true,date:Date(timeIntervalSince1970:19000))
    let plain=try! PropertyListEncoder().encode(value)
    check(Array(plain.prefix(8)) == Array("bplist00".utf8))
    check((try! PropertyListDecoder().decode(KeyedProbe.self,from:plain)) == value)
    do { _ = try PropertyListDecoder().decode(KeyedProbe.self,from:Data([1,2,3])); preconditionFailure("accepted malformed plist") }
    catch {}
    let encoder=pd_archive_create()
    try! encoder.encodeEncodable(value,forKey:"fixture")
    guard let object=pd_archive_finish(encoder), let decoder=pd_archive_read(object) else { trace("Native keyed archive reopen failed"); preconditionFailure() }
    check(decoder.decodeDecodable(KeyedProbe.self,forKey:"fixture") == value)
    check(decoder.decodeDecodable(KeyedProbe.self,forKey:"missing") == nil)
    check(decoder.decodeDecodable([String].self,forKey:"fixture") == nil)
    trace("PD_FOUNDATION_KEYED_ARCHIVE_PASS actual bplist, nested Codable, invalid data, wrong value type, missing key")
}
#endif

#if PD_SECURE_PORT
@_silgen_name("pd_test_secure_native") func pd_test_secure_native()->Int32
#endif

#if PD_PUBLISHERS_PORT
private final class OneAtATime<T>: Subscriber {
    typealias Input = T
    typealias Failure = Never
    var subscription: (any Subscription)?
    var values: [T] = []
    func receive(subscription: any Subscription) {
        self.subscription = subscription
    }
    func receive(_ value: T) -> Subscribers.Demand {
        values.append(value)
        return .none
    }
    func receive(completion: Subscribers.Completion<Never>) {}
}

func testPublishers() {
        let center = pd_pub_notification_default()
        let wanted = pd_pub_notification_name("PureDarwinFixtureNotification")
        let irrelevant = pd_pub_notification_name("PureDarwinOtherNotification")
        let sender = NSObject()
        let differentObject = NSObject()
        let sub = OneAtATime<Notification>()
        center.publisher(for: wanted, object: sender).subscribe(sub)
        check(sub.subscription != nil)
        pd_pub_notification_post(center,wanted,sender)
        check(sub.values.isEmpty)
        sub.subscription?.request(.max(1))
        pd_pub_notification_post(center,irrelevant,sender)
        pd_pub_notification_post(center,wanted,differentObject)
        check(sub.values.isEmpty)
        pd_pub_notification_post(center,wanted,sender)
        pd_pub_notification_post(center,wanted,sender)
        check(sub.values.count == 1 && pd_pub_notification_equal(sub.values[0].name, wanted) != 0)
        sub.subscription?.request(.max(1))
        pd_pub_notification_post(center,wanted,sender)
        check(sub.values.count == 2)
        sub.subscription?.cancel()
        sub.subscription?.request(.unlimited)
        pd_pub_notification_post(center,wanted,sender)
        check(sub.values.count == 2)
        trace("PD_FOUNDATION_NOTIFICATION_PUBLISHER_PASS")

        let timer = NSTimer.publish(every: 0.005, tolerance: 0.001, on: pd_pub_current_runloop(), in: pd_pub_runloop_default_mode())
        let ticks = OneAtATime<Date>()
        timer.subscribe(ticks)
        ticks.subscription?.request(.max(1))
        pd_pub_runloop_pump(0.04)
        check(ticks.values.isEmpty)
        let connection = timer.connect()
        pd_pub_runloop_pump(0.07)
        check(ticks.values.count == 1)
        ticks.subscription?.request(.max(1))
        pd_pub_runloop_pump(0.07)
        check(ticks.values.count == 2 && ticks.values[0] <= ticks.values[1])
        connection.cancel()
        ticks.subscription?.request(.unlimited)
        pd_pub_runloop_pump(0.07)
        check(ticks.values.count == 2)
        ticks.subscription?.cancel()
        trace("PD_FOUNDATION_TIMER_PUBLISHER_PASS")
    }

#endif
