public import _FoundationCShims
private enum ArchiveValueError: Error { case invalidKey, valueTooLarge }
private let pdMaximumKeyedValueSize = 1_048_576

extension NSKeyedArchiver {
    public func encodeEncodable<T: Encodable>(_ value: T,forKey key: String) throws {
        guard !key.utf8.contains(0),!key.isEmpty else { throw ArchiveValueError.invalidKey }
        let encoded = try PropertyListEncoder().encode(value)
        guard encoded.count <= pdMaximumKeyedValueSize else { throw ArchiveValueError.valueTooLarge }
        key.withCString { name in
            encoded.withUnsafeBytes { bytes in
                pd_archive_bytes(self,name,bytes.baseAddress?.assumingMemoryBound(to:UInt8.self),UInt(bytes.count))
            }
        }
    }
}

extension NSKeyedUnarchiver {
    public func decodeDecodable<T: Decodable>(_ type: T.Type,forKey key: String) -> T? {
        guard !key.utf8.contains(0),!key.isEmpty else { return nil }
        var count:UInt=0
        guard let bytes = key.withCString({ pd_unarchive_bytes(self,$0,&count) }),
              count > 0,count <= pdMaximumKeyedValueSize else { return nil }
        return try? PropertyListDecoder().decode(type,from:Data(bytes:bytes,count:Int(count)))
    }
}
