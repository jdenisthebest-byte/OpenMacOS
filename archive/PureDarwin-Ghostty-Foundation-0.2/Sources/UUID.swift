import CPDFormatting

public typealias uuid_t = (UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8,UInt8)
public struct UUID: Sendable, Hashable, Codable, CustomStringConvertible {
    public private(set) var uuid: uuid_t
    public init(uuid: uuid_t) { self.uuid=uuid }
    public init() {
        var bytes=[UInt8](repeating:0,count:16)
        bytes.withUnsafeMutableBytes { p in pd_random_bytes(p.baseAddress!,p.count) }
        bytes[6]=(bytes[6]&0x0F)|0x40
        bytes[8]=(bytes[8]&0x3F)|0x80
        self.init(bytes)
    }
    private init(_ b: [UInt8]) { uuid=(b[0],b[1],b[2],b[3],b[4],b[5],b[6],b[7],b[8],b[9],b[10],b[11],b[12],b[13],b[14],b[15]) }
    private var bytes: [UInt8] { withUnsafeBytes(of:uuid) { Array($0) } }
    public init?(uuidString: __shared String) {
        let inBytes=Array(uuidString.utf8)
        guard inBytes.count==36 else { return nil }
        var out:[UInt8]=[]
        var high:UInt8?=nil
        for i in inBytes.indices {
            let a=inBytes[i]
            if [8,13,18,23].contains(i) { if a != 45 { return nil }; continue }
            let b:UInt8
            switch a {
                case 48...57: b=a-48
                case 65...70: b=a-55
                case 97...102: b=a-87
                default: return nil
            }
            if let h=high { out.append(h*16+b); high=nil } else { high=b }
        }
        guard out.count==16 else { return nil }
        self.init(out)
    }
    public var uuidString: String {
        let table=Array("0123456789ABCDEF".utf8)
        var out:[UInt8]=[]
        for (i,b) in bytes.enumerated() {
            if [4,6,8,10].contains(i) { out.append(45) }
            out.append(table[Int(b>>4)])
            out.append(table[Int(b&15)])
        }
        return String(decoding:out,as:UTF8.self)
    }
    public var description: String { uuidString }
    public static func ==(lhs: UUID,rhs: UUID) -> Bool { lhs.bytes==rhs.bytes }
    public func hash(into hasher: inout Hasher) { for b in bytes { hasher.combine(b) } }
    public init(from decoder: any Decoder) throws {
        let c=try decoder.singleValueContainer()
        let text=try c.decode(String.self)
        guard let value=UUID(uuidString:text) else { throw DecodingError.dataCorruptedError(in:c,debugDescription:"Invalid UUID") }
        self=value
    }
    public func encode(to encoder: any Encoder) throws { var c=encoder.singleValueContainer(); try c.encode(uuidString) }
}
