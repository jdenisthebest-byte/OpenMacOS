public import _FoundationCShims

public enum PDSecureArchiveError: Error { case invalidOrUnsupportedArchive }

extension NSKeyedUnarchiver {
    public static func unarchivedObject<T>(ofClass type:T.Type, from data:Data) throws -> T? where T:NSObject, T:NSCoding {
        guard let value = pd_unarchive_secure_root(data._bridgeToObjectiveC(),type) as? T else {
            throw PDSecureArchiveError.invalidOrUnsupportedArchive
        }
        return value
    }
}

extension NSCoder {
    public func decodeObject<T>(of type:T.Type,forKey key:String) -> T? where T:NSObject,T:NSCoding {
        guard !key.utf8.contains(0),!key.isEmpty else {return nil}
        return key.withCString {pd_decode_secure_leaf(self,type,$0)} as? T
    }
}

extension Date: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC()->NSDate { pd_nsdate_from_interval(timeIntervalSinceReferenceDate) }
    public static func _forceBridgeFromObjectiveC(_ x:NSDate,result:inout Date?) {
        result=Date(timeIntervalSinceReferenceDate:pd_nsdate_interval(x))
    }
    public static func _conditionallyBridgeFromObjectiveC(_ x:NSDate,result:inout Date?)->Bool {
        _forceBridgeFromObjectiveC(x,result:&result);return true
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ x:NSDate?)->Date {
        guard let x else {preconditionFailure("Cannot bridge nil NSDate")}
        return Date(timeIntervalSinceReferenceDate:pd_nsdate_interval(x))
    }
}
