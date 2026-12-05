public import Combine

@MainActor enum RenderObservable {
    typealias Registration = (ObjectIdentifier, (@escaping ()->Void)->AnyCancellable)->Void
    static var register: Registration?
    static func watch<O:ObservableObject>(_ obj:O) {
        register?(ObjectIdentifier(obj)) { refresh in
            obj.objectWillChange.sink { _ in refresh() }
        }
    }
}

@MainActor @propertyWrapper @frozen public struct ObservedObject<ObjectType:ObservableObject>:DynamicProperty {
    @MainActor @dynamicMemberLookup public struct Wrapper {
        let object:ObjectType
        public subscript<Value>(dynamicMember path:ReferenceWritableKeyPath<ObjectType,Value>)->Binding<Value> {
            Binding(get:{object[keyPath:path]},set:{object[keyPath:path]=$0})
        }
    }
    private let trackSeed: UInt
    private let object:ObjectType
    public init(wrappedValue:ObjectType) {trackSeed=0;object=wrappedValue}
    public var wrappedValue:ObjectType {RenderObservable.watch(object);return object}
    public var projectedValue:Wrapper {RenderObservable.watch(object);return Wrapper(object:object)}
}

public extension ObservableObject {
    static var environmentStore:WritableKeyPath<EnvironmentValues,Self?> {
        \EnvironmentValues[observable:ObjectIdentifier(Self.self)]
    }
}
@MainActor @propertyWrapper public struct EnvironmentObject<ObjectType:ObservableObject>:DynamicProperty {
    @MainActor @dynamicMemberLookup public struct Wrapper {
        let object:ObjectType
        public subscript<Value>(dynamicMember path:ReferenceWritableKeyPath<ObjectType,Value>)->Binding<Value> {
            Binding(get:{object[keyPath:path]},set:{object[keyPath:path]=$0})
        }
    }
    public init(){}
    public func error()->Never {preconditionFailure("Required environment object is not available in this view tree")}
    public var wrappedValue:ObjectType {
        guard let object=RenderEnvironment.values[keyPath:ObjectType.environmentStore] else {error()}
        RenderObservable.watch(object)
        return object
    }
    public var projectedValue:Wrapper {Wrapper(object:wrappedValue)}
}
public extension View {
    func environmentObject<T:ObservableObject>(_ object:T)->some View {
        environment(T.environmentStore,object)
    }
}
