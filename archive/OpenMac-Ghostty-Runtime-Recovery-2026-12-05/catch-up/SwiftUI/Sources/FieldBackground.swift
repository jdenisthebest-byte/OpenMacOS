private enum PlainFieldEnvironment:EnvironmentKey {static let defaultValue=false}
extension EnvironmentValues {
    var nativePlainField:Bool {
        get {self[PlainFieldEnvironment.self]}
        set {self[PlainFieldEnvironment.self]=newValue}
    }
}
@MainActor public protocol TextFieldStyle {
    associatedtype Body:View
    @ViewBuilder func _body(configuration:TextField<Text>)->Body
}
public struct PlainTextFieldStyle:TextFieldStyle {
    public init(){}
    public func _body(configuration:TextField<Text>)->some View {
        configuration.environment(\.nativePlainField,true)
    }
}
private struct NativeFieldStyleScope<Content:View>:View {
    let base:Content
    let plain:Bool
    var body:some View {base.environment(\.nativePlainField,plain)}
}
public extension View {
    func textFieldStyle<S:TextFieldStyle>(_ style:S)->some View {NativeFieldStyleScope(base:self,plain:style is PlainTextFieldStyle)}
}

public struct _BackgroundModifier<Background:View>:ViewModifier {
    public var background:Background
    public var alignment:Alignment
    public init(background:Background,alignment:Alignment) {self.background=background;self.alignment=alignment}
    public func body(content:Content)->some View {
        BackgroundScope(base:content,background:background,alignment:alignment)
    }
}
public extension View {
    func background<B:View>(_ background:B,alignment:Alignment = .center)->some View {
        modifier(_BackgroundModifier(background:background,alignment:alignment))
    }
    func background<B:View>(alignment:Alignment = .center,@ViewBuilder content:()->B)->some View {
        background(content(),alignment:alignment)
    }
}
