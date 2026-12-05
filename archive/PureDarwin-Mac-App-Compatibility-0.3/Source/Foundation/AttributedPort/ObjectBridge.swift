public import _FoundationCShims

extension Bool {
    public func _bridgeToObjectiveC() -> NSNumber { pd_obj_boolean(self ? 1 : 0) }
}
extension Int {
    public func _bridgeToObjectiveC() -> NSNumber { pd_obj_integer(self) }
    public static func _conditionallyBridgeFromObjectiveC(_ source: NSNumber,result: inout Int?) -> Bool {
        var value = 0
        let accepted = pd_obj_int_extract(source,&value) != 0
        result = accepted ? value : nil
        return accepted
    }
    public static func _forceBridgeFromObjectiveC(_ source: NSNumber,result: inout Int?) {
        guard _conditionallyBridgeFromObjectiveC(source,result:&result) else { preconditionFailure("NSNumber cannot be represented exactly as Int") }
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ source: NSNumber?) -> Int {
        guard let source else { preconditionFailure("Cannot bridge nil NSNumber to Int") }
        var result:Int?; _forceBridgeFromObjectiveC(source,result:&result);return result!
    }
}

private func pdBox<T>(_ value:T) -> AnyObject {
    if let text = value as? String {return pdObjCString(text)}
    if let flag = value as? Bool {return pd_obj_boolean(flag ? 1 : 0)}
    if let count = value as? Int {return pd_obj_integer(count)}
    if let data = value as? Data {return data._bridgeToObjectiveC()}
    if let url = value as? URL {return url._bridgeToObjectiveC()}
    return value as AnyObject
}
private func pdUnbox<T>(_ value:Any, as type:T.Type) -> T? {
    if type == String.self, let text = value as? NSString {return pdSwiftString(text) as? T}
    if type == Int.self, let number = value as? NSNumber {
        var n:Int?
        if Int._conditionallyBridgeFromObjectiveC(number,result:&n) {return n.flatMap { $0 as? T }}
        return nil
    }
    if type == Bool.self,let number=value as? NSNumber {
        var n:Int?
        guard Int._conditionallyBridgeFromObjectiveC(number,result:&n), n == 0 || n == 1 else {return nil}
        return (n == 1) as? T
    }
    return value as? T
}
extension Dictionary {
    public func _bridgeToObjectiveC() -> NSDictionary {
        let native = pd_obj_dict()
        for (key,value) in self {
            precondition(pd_obj_set_entry(native,pdBox(key),pdBox(value)) != 0,
                         "Dictionary key has no NSCopying bridge")
        }
        return native
    }
    public static func _conditionallyBridgeFromObjectiveC(_ source:NSDictionary,result:inout Self?) -> Bool {
        guard let keys = pd_info_keys(source) else { result = nil; return false }
        var dict = Self(minimumCapacity:Int(pd_info_key_count(keys)))
        for index in 0..<pd_info_key_count(keys) {
            guard let key=pd_info_key_at(keys,index), let value=pd_info_value(source,key),
                  let k=pdUnbox(key,as:Key.self), let v=pdUnbox(value,as:Value.self) else {
                result=nil;return false
            }
            dict[k]=v
        }
        result=dict
        return true
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ source:NSDictionary?) -> Self {
        guard let source else {return [:]}
        var result:Self?
        precondition(_conditionallyBridgeFromObjectiveC(source,result:&result),"NSDictionary element has incompatible Swift type")
        return result!
    }
}
extension Set {
    public func _bridgeToObjectiveC() -> NSSet {
        let native = pd_obj_set()
        for value in self { pd_obj_set_add(native,pdBox(value)) }
        return native
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ source:NSSet?) -> Self {
        guard let source else { return [] }
        let values = pd_obj_set_items(source)
        var set = Self(minimumCapacity:Int(pd_info_key_count(values)))
        for index in 0..<pd_info_key_count(values) {
            guard let value = pd_info_key_at(values,index), let resolved=pdUnbox(value,as:Element.self) else {
                preconditionFailure("NSSet element has incompatible Swift type")
            }
            set.insert(resolved)
        }
        return set
    }
}
