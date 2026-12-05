import Foundation
internal import PDOpenSSL

protocol HashFunctionImplementationDetails: HashFunction where Digest: DigestPrivate {
    static var opensslName: String { get }
}
extension Insecure.MD5 { static var opensslName: String { "MD5" } }
extension Insecure.SHA1 { static var opensslName: String { "SHA1" } }
extension SHA256 { static var opensslName: String { "SHA256" } }
extension SHA384 { static var opensslName: String { "SHA384" } }
extension SHA512 { static var opensslName: String { "SHA512" } }

private final class DigestContext {
    let pointer: OpaquePointer
    init(algorithm: String) {
        guard let type = EVP_get_digestbyname(algorithm), let context = EVP_MD_CTX_new() else {
            preconditionFailure("OpenSSL cannot allocate \(algorithm) digest context")
        }
        guard EVP_DigestInit_ex(context, type, nil) == 1 else {
            EVP_MD_CTX_free(context)
            preconditionFailure("OpenSSL cannot initialize \(algorithm) digest context")
        }
        self.pointer = context
    }
    init(copying other: DigestContext) {
        guard let context = EVP_MD_CTX_new() else {
            preconditionFailure("OpenSSL cannot allocate a digest context")
        }
        guard EVP_MD_CTX_copy_ex(context, other.pointer) == 1 else {
            EVP_MD_CTX_free(context)
            preconditionFailure("OpenSSL cannot copy the digest context")
        }
        self.pointer = context
    }
    deinit { EVP_MD_CTX_free(pointer) }
}

struct OpenSSLDigestImpl<H: HashFunctionImplementationDetails> {
    private var context = DigestContext(algorithm: H.opensslName)

    mutating func update(data: UnsafeRawBufferPointer) {
        if !isKnownUniquelyReferenced(&context) { context = DigestContext(copying: context) }
        precondition(EVP_DigestUpdate(context.pointer, data.baseAddress, data.count) == 1,
                     "OpenSSL digest update failed")
    }

    func finalize() -> H.Digest {
        let copy = DigestContext(copying: context)
        return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 64) { bytes in
            defer { OPENSSL_cleanse(bytes.baseAddress, bytes.count) }
            var length: UInt32 = 0
            precondition(EVP_DigestFinal_ex(copy.pointer, bytes.baseAddress, &length) == 1 &&
                         length == H.Digest.byteCount, "OpenSSL digest finalization failed")
            return H.Digest(bufferPointer: UnsafeRawBufferPointer(start: bytes.baseAddress, count: Int(length)))!
        }
    }
}

func openSSLSafeCompare<L: ContiguousBytes, R: ContiguousBytes>(_ lhs: L, _ rhs: R) -> Bool {
    lhs.withUnsafeBytes { left in
        rhs.withUnsafeBytes { right in
            left.count == right.count && (left.isEmpty || CRYPTO_memcmp(left.baseAddress, right.baseAddress, left.count) == 0)
        }
    }
}

@discardableResult func memset_s(_ storage: UnsafeMutableRawPointer?, _ capacity: Int, _ value: Int32, _ count: Int) -> Int32 {
    precondition(value == 0 && count >= 0 && count <= capacity, "unexpected clean-up request")
    if let storage, count != 0 { OPENSSL_cleanse(storage, count) }
    return 0
}

extension UnsafeMutableRawBufferPointer {
    func initializeWithRandomBytes(count: Int) {
        precondition(count >= 0 && count <= self.count && count <= Int(Int32.max))
        guard count != 0 else { return }
        precondition(RAND_bytes(baseAddress?.assumingMemoryBound(to: UInt8.self), Int32(count)) == 1,
                     "OpenSSL random generation failed")
    }
}
