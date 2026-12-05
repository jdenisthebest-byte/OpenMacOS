// Targeted Foundation JSON encoder with genuine Swift Codable containers.
private final class JSONCell {
    enum Value {
        case null, boolean(Bool), string(String), number(String), array([JSONCell]), object([String:JSONCell])
    }
    var value: Value?
    init(_ value:Value?=nil) { self.value=value }
}
private struct JSONIndex: CodingKey {
    let intValue:Int?
    let stringValue:String
    init(intValue:Int) { self.intValue=intValue; self.stringValue="Index \(intValue)" }
    init(stringValue:String) { intValue=nil; self.stringValue=stringValue }
}
open class JSONEncoder {
    public struct OutputFormatting: OptionSet, Sendable {
        public let rawValue:UInt
        public init(rawValue:UInt) { self.rawValue=rawValue }
        public static let prettyPrinted=Self(rawValue:1), sortedKeys=Self(rawValue:2), withoutEscapingSlashes=Self(rawValue:8)
    }
    public enum NonConformingFloatEncodingStrategy: Sendable { case `throw`,convertToString(positiveInfinity:String,negativeInfinity:String,nan:String) }
    public var outputFormatting:OutputFormatting=[]
    public var nonConformingFloatEncodingStrategy:NonConformingFloatEncodingStrategy = .throw
    public var userInfo:[CodingUserInfoKey:Any]=[:]
    public init() {}
    open func encode<T:Encodable>(_ value:T)throws -> Data {
        let root=JSONCell()
        let writer=JSONTreeEncoder(root,[],userInfo,nonConformingFloatEncodingStrategy)
        try writer.put(value)
        if root.value==nil { throw writer.failure(value,"Value encoded no JSON") }
        let text=try render(root,depth:0)
        return Data(text.utf8)
    }
    private func render(_ cell:JSONCell,depth:Int)throws ->String {
        guard depth<=256 else { throw EncodingError.invalidValue(depth,.init(codingPath:[],debugDescription:"JSON depth exceeds 256")) }
        let pretty=outputFormatting.contains(.prettyPrinted)
        let join=pretty ? ",\n" : ","
        let indent=pretty ? String(repeating:"  ",count:depth+1) : ""
        let tail=pretty ? String(repeating:"  ",count:depth) : ""
        switch cell.value ?? .object([:]) {
        case .null:return "null"
        case .boolean(let b):return b ? "true":"false"
        case .string(let s):return quote(s)
        case .number(let n):return n
        case .array(let a):
            let body=try a.map { indent + (try render($0,depth:depth+1)) }.joined(separator:join)
            if a.isEmpty || !pretty {return "["+body+"]"}
            return "[\n"+body+"\n"+tail+"]"
        case .object(let o):
            let keys=outputFormatting.contains(.sortedKeys) ? o.keys.sorted():Array(o.keys)
            let body=try keys.map { indent + quote($0) + (pretty ? " : ":":") + (try render(o[$0]!,depth:depth+1)) }.joined(separator:join)
            if o.isEmpty || !pretty {return "{"+body+"}"}
            return "{\n"+body+"\n"+tail+"}"
        }
    }
    private func quote(_ s:String)->String {
        var out="\""
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 34:out+="\\\""
            case 92:out+="\\\\"
            case 47:out+=outputFormatting.contains(.withoutEscapingSlashes) ? "/" : "\\/"
            case 8:out+="\\b"
            case 12:out+="\\f"
            case 10:out+="\\n"
            case 13:out+="\\r"
            case 9:out+="\\t"
            case 0...31:
                let h=String(scalar.value,radix:16);out+="\\u"+String(repeating:"0",count:4-h.count)+h
            default:out.unicodeScalars.append(scalar)
            }
        }
        return out+"\""
    }
}
private struct JSONTreeEncoder: Encoder, SingleValueEncodingContainer {
    let slot:JSONCell
    let codingPath:[CodingKey]
    let userInfo:[CodingUserInfoKey:Any]
    let floats:JSONEncoder.NonConformingFloatEncodingStrategy
    init(_ slot:JSONCell,_ path:[CodingKey],_ info:[CodingUserInfoKey:Any],_ floats:JSONEncoder.NonConformingFloatEncodingStrategy) {
        self.slot=slot; codingPath=path;userInfo=info;self.floats=floats
    }
    func child(_ slot:JSONCell,_ key:CodingKey)->Self { Self(slot,codingPath+[key],userInfo,floats) }
    func failure(_ x:Any,_ reason:String)->EncodingError { .invalidValue(x,.init(codingPath:codingPath,debugDescription:reason)) }
    func container<Key:CodingKey>(keyedBy type:Key.Type)->KeyedEncodingContainer<Key> {
        if slot.value==nil {slot.value = .object([:])}
        return KeyedEncodingContainer(JSONObject<Key>(encoder:self))
    }
    func unkeyedContainer()->UnkeyedEncodingContainer {
        if slot.value==nil {slot.value = .array([])}
        return JSONArray(encoder:self)
    }
    func singleValueContainer()->SingleValueEncodingContainer { self }
    func encodeNil() throws { slot.value = .null }
    func encode<T>(_ value:T)throws where T:Encodable { try put(value) }
    func put<T:Encodable>(_ x:T)throws {
        guard codingPath.count<=256 else { throw failure(x,"JSON depth exceeds 256") }
        switch x {
        case let y as Bool:slot.value = .boolean(y)
        case let y as String:slot.value = .string(y)
        case let y as Int:slot.value = .number(String(y))
        case let y as Int8:slot.value = .number(String(y))
        case let y as Int16:slot.value = .number(String(y))
        case let y as Int32:slot.value = .number(String(y))
        case let y as Int64:slot.value = .number(String(y))
        case let y as UInt:slot.value = .number(String(y))
        case let y as UInt8:slot.value = .number(String(y))
        case let y as UInt16:slot.value = .number(String(y))
        case let y as UInt32:slot.value = .number(String(y))
        case let y as UInt64:slot.value = .number(String(y))
        case let y as Double:try putFloat(y)
        case let y as Float:try putFloat(y)
        case let y as URL:slot.value = .string(y.absoluteString)
        case let y as Data:slot.value = .string(y.base64EncodedString())
        default:try x.encode(to:self)
        }
    }
    func putFloat<T:BinaryFloatingPoint>(_ value:T)throws {
        if value.isFinite {slot.value = .number(String(describing:value));return}
        switch floats {
        case .throw:throw failure(value,"Non-finite number cannot be encoded in JSON")
        case .convertToString(let p,let n,let nan):slot.value = .string(value.isNaN ? nan : value>0 ? p : n)
        }
    }
}
private struct JSONObject<Key:CodingKey>: KeyedEncodingContainerProtocol {
    let encoder:JSONTreeEncoder
    var codingPath:[CodingKey] { encoder.codingPath }
    private func child(_ key:CodingKey)->JSONTreeEncoder {
        guard case .object(var o)=encoder.slot.value else { preconditionFailure("Mixed JSON containers") }
        encoder.slot.value=nil
        let cell=JSONCell()
        o[key.stringValue]=cell
        encoder.slot.value = .object(o)
        return encoder.child(cell,key)
    }
    mutating func encodeNil(forKey key:Key)throws { try child(key).encodeNil() }
    mutating func encode<T:Encodable>(_ value:T,forKey key:Key)throws { try child(key).put(value) }
    mutating func nestedContainer<N:CodingKey>(keyedBy:N.Type,forKey key:Key)->KeyedEncodingContainer<N> { child(key).container(keyedBy:keyedBy) }
    mutating func nestedUnkeyedContainer(forKey key:Key)->UnkeyedEncodingContainer {child(key).unkeyedContainer()}
    mutating func superEncoder()->Encoder { child(JSONIndex(stringValue:"super")) }
    mutating func superEncoder(forKey key:Key)->Encoder {child(key)}
}
private struct JSONArray:UnkeyedEncodingContainer {
    let encoder:JSONTreeEncoder
    var codingPath:[CodingKey] { encoder.codingPath }
    var count:Int { if case .array(let a)=encoder.slot.value {return a.count}; return 0 }
    private func append()->JSONTreeEncoder {
        guard case .array(var a)=encoder.slot.value else {preconditionFailure("Mixed JSON containers")}
        encoder.slot.value=nil
        let key=JSONIndex(intValue:a.count), cell=JSONCell()
        a.append(cell);encoder.slot.value = .array(a)
        return encoder.child(cell,key)
    }
    mutating func encodeNil()throws {try append().encodeNil()}
    mutating func encode<T:Encodable>(_ value:T)throws {try append().put(value)}
    mutating func nestedContainer<N:CodingKey>(keyedBy:N.Type)->KeyedEncodingContainer<N> {append().container(keyedBy:keyedBy)}
    mutating func nestedUnkeyedContainer()->UnkeyedEncodingContainer {append().unkeyedContainer()}
    mutating func superEncoder()->Encoder {append()}
}
