public import _FoundationCShims
public import PDKVO

public struct NSKeyValueObservedChange<Value> {
    public let newValue: Value?
    public let oldValue: Value?
    public let isPrior: Bool
}

open class NSKeyValueObservation {
    private let token: PDKVOHandle
    fileprivate init(_ token: PDKVOHandle) { self.token = token }
    open func invalidate() { pd_observe_remove(token) }
    deinit { pd_observe_remove(token) }
}
public protocol _KeyValueCodingAndObserving: AnyObject {}
extension NSObject: _KeyValueCodingAndObserving {}
extension _KeyValueCodingAndObserving {
    public func observe<Value>(_ keyPath: KeyPath<Self,Value>, options: NSKeyValueObservingOptions = [],
                               changeHandler: @escaping (Self,NSKeyValueObservedChange<Value>)->Void) -> NSKeyValueObservation {
        guard let name = keyPath._kvcKeyPathString, let observed = self as? NSObject else {
            preconditionFailure("Observation requires an Objective-C compatible key path and NSObject")
        }
        let token = name.withCString { path in
            pd_observe_add(observed,path,options) { object, old, new, prior in
                guard let typed = object as? Self else { return }
                changeHandler(typed,.init(newValue:pdKVOValue(new), oldValue:pdKVOValue(old), isPrior:prior != 0))
            }
        }
        return NSKeyValueObservation(token)
    }
}

private func pdKVOValue<Value>(_ raw: Any?) -> Value? {
    if let cast = raw as? Value { return cast }
    if Value.self == Int.self || Value.self == Bool.self {
        var valid:Int32 = 0
        let i=pd_kvo_integer(raw,&valid)
        if valid != 0 {
            return Value.self == Bool.self ? ((i != 0) as? Value) : (i as? Value)
        }
    }
    return nil
}
