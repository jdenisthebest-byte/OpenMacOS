import Foundation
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
        let en = Locale(identifier:"en_US")
        let units: Swift.Duration.UnitsFormatStyle = .units(allowed:[.hours,.minutes,.seconds],width:.abbreviated)
        let a=(Swift.Duration.seconds(3661)).formatted(units.locale(en))
        print("PD_DURATION_EN \(a)")
        precondition(has(a,"1 hr") && has(a,"1 min") && has(a,"1 sec"))
        let fr=Swift.Duration.seconds(1.5).formatted(Swift.Duration.UnitsFormatStyle(allowedUnits:[.seconds],width:.narrow,fractionalPart:.show(length:1)).locale(.init(identifier:"fr_FR")))
        print("PD_DURATION_FR \(fr)")
        precondition(has(fr,"1,5"))
        let negative=Swift.Duration.seconds(-90).formatted(units.locale(en))
        precondition(negative.hasPrefix("-1 min"))
        let cap:Swift.Duration.UnitsFormatStyle = .units(allowed:[.hours,.minutes,.seconds],width:.abbreviated,maximumUnitCount:1)
        let rounded=Swift.Duration.seconds(3590).formatted(cap.locale(en))
        precondition(has(rounded,"60 min"))
        let fixed=UUID(uuidString:"00112233-4455-6677-8899-aabbccddeeff")!
        precondition(fixed.uuidString=="00112233-4455-6677-8899-AABBCCDDEEFF")
        precondition(UUID(uuidString:"00112233/4455-6677-8899-AABBCCDDEEFF")==nil)
        let generated=UUID()
        precondition(generated != fixed && UUID(uuidString:generated.uuidString)==generated)
        #if PD_DATA_PORT
        var bytes=Data((0..<80).map(UInt8.init))
        let snapshot=bytes
        bytes[10]=200
        precondition(snapshot[10]==10 && bytes[10]==200)
        precondition(snapshot==Data._unconditionallyBridgeFromObjectiveC(snapshot._bridgeToObjectiveC()))
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.sortedKeys]
        let payload=try! encoder.encode(ProbeValue(message:"café",counts:[1,2,3],data:Data([65,66,67])))
        let actual=Swift.String(decoding:payload,as:UTF8.self)
        print("PD_FOUNDATION_JSON \(actual)")
        precondition(actual=="{\"counts\":[1,2,3],\"data\":\"QUJD\",\"message\":\"café\"}")
        do { _=try encoder.encode(Double.infinity); preconditionFailure("nonfinite JSON was accepted") } catch {}
        let url=URL(fileURLWithPath:"/tmp/pd-foundation-encoding-probe.json")
        try! payload.write(to:url,options:NSDataWritingOptions(rawValue:1))
        precondition((try! Data(contentsOf:url))==payload)
        precondition(URL(string:"https://example.invalid/a?q=v#top")?.host == "example.invalid")
        let m=Measurement(value:120,unit:pd_seconds())
        precondition(m.converted(to:pd_minutes()).value==2)
        let event="café"
        let local:LocalizedStringResource="Open \(event) 100%"
        precondition(local.resolved()=="Open café 100%")
        precondition(" A\nB ".trimmingCharacters(in:.whitespacesAndNewlines)=="A\nB")
        precondition("a\nb\n".components(separatedBy:.newlines)==["a","b",""])
        let parts=URLComponents(url:URL(string:"https://example.invalid/a/b?q=v")!,resolvingAgainstBaseURL:false)
        precondition(parts?.path=="/a/b")
        let native = NSNotification(name:NSNotificationName(rawValue:Locale(identifier:"en_US")._bridgeToObjectiveC().localeIdentifier()!),object:nil,userInfo:nil)
        let notification=Notification._unconditionallyBridgeFromObjectiveC(native)
        precondition(notification.object == nil && notification.userInfo == nil)
        precondition(Swift.String(cString:pd_nsstring_utf8(notification.name.rawValue)!)=="en_US")
        print("PD_FOUNDATION_NOTIFICATION_PASS native NSNotification bridging")
        print("PD_FOUNDATION_DATA_JSON_MEASUREMENT_PASS Swift storage COW Codable native data URL file round-trip duration conversion")
        #endif
        print("PD_FOUNDATION_DURATION_UUID_PASS localized units rounding UUID round-trip")
    }
}
