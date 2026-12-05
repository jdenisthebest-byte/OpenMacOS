public import _FoundationCShims

public struct Notification {
    public var name:NSNotificationName
    public var object:Any?
    public var userInfo:[AnyHashable:Any]?
    public init(name:NSNotificationName,object:Any?=nil,userInfo:[AnyHashable:Any]?=nil) {
        self.name=name;self.object=object;self.userInfo=userInfo
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ note:NSNotification?)->Notification {
        guard let note else {preconditionFailure("Cannot bridge nil NSNotification")}
        var info:[AnyHashable:Any]?
        if let native=pd_notification_info(note), let keys=pd_info_keys(native) {
            var values:[AnyHashable:Any]=[:]
            for i in 0..<pd_info_key_count(keys) {
                guard let key=pd_info_key_at(keys,i), let value=pd_info_value(native,key) else {continue}
                if let text=pd_nsstring_utf8(key) { values[AnyHashable(String(cString:text))]=value }
                else if let typed=key as? AnyHashable { values[typed]=value }
            }
            info=values
        }
        return .init(name:pd_notification_name(note),object:pd_notification_object(note),userInfo:info)
    }
}
