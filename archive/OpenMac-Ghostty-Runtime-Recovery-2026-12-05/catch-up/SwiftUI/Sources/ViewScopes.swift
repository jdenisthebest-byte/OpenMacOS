import Combine
@MainActor public protocol ViewModifier {
    associatedtype Body:View
    typealias Content=_ViewModifier_Content<Self>
    @ViewBuilder func body(content:Content)->Body
}

public struct _ViewModifier_Content<Modifier:ViewModifier>:View {
    let hosted:AnyView
    public var body:some View {hosted}
}
public struct ModifiedContent<Content,Modifier> {
    public var content:Content
    public var modifier:Modifier
    public init(content:Content,modifier:Modifier){self.content=content;self.modifier=modifier}
}
extension ModifiedContent:View where Content:View,Modifier:ViewModifier {
    public var body:Modifier.Body {modifier.body(content:.init(hosted:AnyView(content)))}
}
public extension View {
    func modifier<T:ViewModifier>(_ modifier:T)->ModifiedContent<Self,T> {
        .init(content:self,modifier:modifier)
    }
}

public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue:Value {get}
    static func _valuesEqual(_ a:Value,_ b:Value)->Bool
}
public extension EnvironmentKey {
    static func _valuesEqual(_ a:Value,_ b:Value)->Bool {false}
}
public extension EnvironmentKey where Value:Equatable {
    static func _valuesEqual(_ a:Value,_ b:Value)->Bool {a==b}
}

public struct EnvironmentValues {
    private var values:[ObjectIdentifier:Any]=[:]
    subscript<Object:ObservableObject>(observable id:ObjectIdentifier)->Object? {
        get {values[id] as? Object}
        set{
            if let newValue {values[id]=newValue}
            else {values.removeValue(forKey:id)}
        }
    }
    public init(){}
    public subscript<K:EnvironmentKey>(_ key:K.Type)->K.Value {
        get {values[ObjectIdentifier(key)] as? K.Value ?? key.defaultValue}
        set {values[ObjectIdentifier(key)]=newValue}
    }
}
private enum BaseFont:EnvironmentKey {static var defaultValue:Font? {nil}}
private enum BaseForeground:EnvironmentKey {static var defaultValue:Color? {nil}}
public extension EnvironmentValues {
    var font:Font? {get {self[BaseFont.self]} set {self[BaseFont.self]=newValue}}
    var foregroundColor:Color? {get {self[BaseForeground.self]} set {self[BaseForeground.self]=newValue}}
}

@MainActor @propertyWrapper public struct Environment<Value>:DynamicProperty {
    public enum Content {case keyPath(KeyPath<EnvironmentValues,Value>)}
    public let content:Content
    public init(_ keyPath:KeyPath<EnvironmentValues,Value>) {content = .keyPath(keyPath)}
    public var wrappedValue:Value {
        switch content {case .keyPath(let keyPath):RenderEnvironment.values[keyPath:keyPath]}
    }
}
@MainActor enum RenderEnvironment {
    static var values=EnvironmentValues()
}
public struct _EnvironmentKeyWritingModifier<Value>:ViewModifier {
    let path:WritableKeyPath<EnvironmentValues,Value>
    let value:Value
    public func body(content:Content)->some View {
        EnvironmentScope(content:content,path:path,value:value)
    }
}
public extension View {
    func environment<Value>(_ keyPath:WritableKeyPath<EnvironmentValues,Value>,_ value:Value)->some View {
        modifier(_EnvironmentKeyWritingModifier(path:keyPath,value:value))
    }
    func font(_ font:Font?)->some View {environment(\.font,font)}
    func foregroundColor(_ color:Color?)->some View {environment(\.foregroundColor,color)}
}

public protocol PreferenceKey {
    associatedtype Value
    static var defaultValue:Value {get}
    static var _isReadableByHost:Bool {get}
    static var _includesRemovedValues:Bool {get}
    static func reduce(value:inout Value,nextValue:()->Value)
    static func _preferenceValuesEqual(_ a:Value,_ b:Value)->Bool
}
public extension PreferenceKey {
    static var _isReadableByHost:Bool {false}
    static var _includesRemovedValues:Bool {false}
    static func _preferenceValuesEqual(_ a:Value,_ b:Value)->Bool {false}
}
public extension PreferenceKey where Value:Equatable {
    static func _preferenceValuesEqual(_ a:Value,_ b:Value)->Bool {a==b}
}
public extension PreferenceKey where Value:ExpressibleByNilLiteral {
    static var defaultValue:Value {nil}
}

@MainActor struct PreferenceContribution {
    let type:ObjectIdentifier
    let value:Any
    let merger:(Any,Any)->Any
    init<K:PreferenceKey>(_ key:K.Type,_ value:K.Value) {
        type=ObjectIdentifier(key);self.value=value
        merger={old,new in
            guard var current=old as? K.Value,let next=new as? K.Value else {return new}
            K.reduce(value:&current,nextValue:{next})
            return current
        }
    }
    init(type:ObjectIdentifier,value:Any,merger:@escaping (Any,Any)->Any) {
        self.type=type;self.value=value;self.merger=merger
    }
}
@MainActor final class PreferenceFrame {
    var values:[ObjectIdentifier:PreferenceContribution]=[:]
    func append(_ c:PreferenceContribution) {
        if let old=values[c.type] {
            values[c.type] = .init(type:c.type,value:c.merger(old.value,c.value),merger:c.merger)
        } else {values[c.type]=c}
    }
    func replace(_ c:PreferenceContribution) {values[c.type]=c}
    func merge(from child:PreferenceFrame) {for pair in child.values {append(pair.value)}}
    func value<K:PreferenceKey>(_ key:K.Type)->K.Value {
        values[ObjectIdentifier(key)]?.value as? K.Value ?? key.defaultValue
    }
}
@MainActor struct PreferenceObservation {
    let key:ObjectIdentifier
    let value:Any
    let notification:(PreferenceObservation?)->Void
    init<K:PreferenceKey>(_ type:K.Type,value:K.Value,perform:@escaping (K.Value)->Void) where K.Value:Equatable {
        key=ObjectIdentifier(type)
        self.value=value
        let identity=key
        notification={old in
            if let old,old.key==identity,let previous=old.value as? K.Value,previous==value {return}
            perform(value)
        }
    }
}
@MainActor enum RenderPreferences {
    static var frame:PreferenceFrame?
    static var pending:((PreferenceObservation)->Void)?
}

public struct _PreferenceWritingModifier<Key:PreferenceKey>:ViewModifier {
    let value:Key.Value
    public func body(content:Content)->some View {PreferenceWriteScope<Content,Key>(content:content,value:value)}
}
public struct _PreferenceActionModifier<Key:PreferenceKey>:ViewModifier where Key.Value:Equatable {
    let task:(Key.Value)->Void
    public func body(content:Content)->some View {PreferenceReadScope<Content,Key>(content:content,perform:task)}
}
public extension View {
    func preference<K:PreferenceKey>(key:K.Type,value:K.Value)->some View {
        modifier(_PreferenceWritingModifier<K>(value:value))
    }
    func onPreferenceChange<K:PreferenceKey>(_ key:K.Type,perform:@escaping (K.Value)->Void)->some View where K.Value:Equatable {
        modifier(_PreferenceActionModifier<K>(task:perform))
    }
}

public enum ColorScheme: Hashable, Sendable { case light, dark }

private enum NativeColorScheme: EnvironmentKey {
    static var defaultValue: ColorScheme { .light }
}
public extension EnvironmentValues {
    var colorScheme: ColorScheme {
        get { self[NativeColorScheme.self] }
        set { self[NativeColorScheme.self] = newValue }
    }
}

public enum ControlSize: Int, CaseIterable, Hashable, Sendable {
    case mini, small, regular, large, extraLarge
    @MainActor var scaledHeight: Double {
        switch self {
        case .mini: 20
        case .small: 25
        case .regular: 32
        case .large: 40
        case .extraLarge: 48
        }
    }
}
private enum ControlSizeKey: EnvironmentKey {
    static let defaultValue = ControlSize.regular
}
public extension EnvironmentValues {
    var controlSize: ControlSize {
        get { self[ControlSizeKey.self] }
        set { self[ControlSizeKey.self] = newValue }
    }
}
public extension View {
    func controlSize(_ controlSize: ControlSize) -> some View { environment(\.controlSize, controlSize) }
}
