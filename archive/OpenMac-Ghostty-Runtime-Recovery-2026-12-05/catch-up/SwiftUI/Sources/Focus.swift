public protocol FocusedValueKey {
    associatedtype Value
}

public struct FocusedValues {
    private var entries:[ObjectIdentifier:Any]=[:]
    public init(){}
    public subscript<K:FocusedValueKey>(_ key:K.Type)->K.Value? {
        get {entries[ObjectIdentifier(key)] as? K.Value}
        set {
            let id=ObjectIdentifier(key)
            if let newValue {entries[id]=newValue}
            else {entries.removeValue(forKey:id)}
        }
    }
    func requiresRefresh(from old:FocusedValues)->Bool {
        guard entries.keys.count==old.entries.keys.count else {return true}
        for (key,value) in entries {
            guard let previous=old.entries[key],type(of:previous)==type(of:value) else {return true}
            // A focus transition refreshes all values. Equal-focus updates
            // automatically refresh comparable values without spinning on
            // arbitrary objects that carry no equality relation.
            if let a=value as? AnyHashable, let b=previous as? AnyHashable,a != b {return true}
        }
        return false
    }
}

@MainActor public protocol DynamicProperty {
    mutating func update()
}
public extension DynamicProperty {
    mutating func update(){}
}
@MainActor @propertyWrapper public struct FocusedValue<Value>:DynamicProperty {
    public enum Content {case path(KeyPath<FocusedValues,Value?>)}
    public let content:Content
    public init(_ keyPath:KeyPath<FocusedValues,Value?>) {content = .path(keyPath)}
    public var wrappedValue:Value? {
        switch content {case .path(let path):FocusRenderScope.active[keyPath:path]}
    }
}

@MainActor @propertyWrapper @frozen public struct FocusState<Value:Hashable>:DynamicProperty {
    @MainActor @propertyWrapper public struct Binding {
        fileprivate let storage:StateValue<Value>
        public var wrappedValue:Value {
            get {storage.access();return storage.value}
            nonmutating set {
                if storage.value != newValue {storage.value=newValue;storage.changed()}
            }
        }
        public var projectedValue:Self {self}
    }
    private let initial: Value
    private let location:StateValue<Value>?
    private let observed:Bool
    public init() where Value == Bool {initial=false;location=StateValue(false);observed=false}
    public init<V:Hashable>() where Value == V? {initial=nil;location=StateValue(nil);observed=false}
    public var wrappedValue:Value {
        get {projectedValue.wrappedValue}
        nonmutating set {projectedValue.wrappedValue=newValue}
    }
    public var projectedValue:Binding {Binding(storage:location ?? StateValue(initial))}
}

@MainActor struct NativeFocusRequest {
    let wanted:()->Bool
    let set:(Bool)->Void
    init(_ binding:FocusState<Bool>.Binding) {
        wanted={binding.wrappedValue}
        set={binding.wrappedValue=$0}
    }
    init<T:Hashable>(_ binding:FocusState<T?>.Binding,equals value:T) {
        wanted={binding.wrappedValue==value}
        set={on in if on {binding.wrappedValue=value} else if binding.wrappedValue==value {binding.wrappedValue=nil}}
    }
}

@MainActor enum FocusRenderScope {
    static var active=FocusedValues()
    static var offered=FocusedValues()
    static var request:NativeFocusRequest?
}
