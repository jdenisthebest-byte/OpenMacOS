public import _FoundationCShims

private struct ObjectiveCError: Error, @unchecked Sendable {
    let object: NSError
    var _domain: String { pd_error_domain(object).map { String(cString:$0) } ?? "NSCocoaErrorDomain" }
    var _code: Int { pd_error_code(object) }
}

public func _convertErrorToNSError(_ error: any Error) -> NSError {
    if let error = error as? ObjectiveCError { return error.object }
    let message = (error as? any LocalizedError)?.errorDescription ?? String(describing:error)
    return error._domain.withCString { domain in message.withCString { pd_error_make(domain,error._code,$0) } }
}

public func _convertNSErrorToError(_ error: NSError?) -> any Error {
    let object = error ?? "NSCocoaErrorDomain".withCString { domain in
        "An unspecified error occurred.".withCString { pd_error_make(domain,-1,$0) }
    }
    return ObjectiveCError(object:object)
}

extension Error {
    public var localizedDescription: String {
        let error = _convertErrorToNSError(self)
        return pd_error_description(error).map { String(cString:$0) } ?? String(describing:self)
    }
}
