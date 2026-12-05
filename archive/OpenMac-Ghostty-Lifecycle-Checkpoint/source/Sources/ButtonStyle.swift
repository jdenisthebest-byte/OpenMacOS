@MainActor public struct ButtonStyleConfiguration {
    public struct Label: View {
        private let content: AnyView
        init(_ content: AnyView) { self.content=content }
        public var body:some View { content }
    }
    public let label:Label
    public let isPressed:Bool
    init(label:Label,isPressed:Bool){self.label=label;self.isPressed=isPressed}
}
@MainActor public protocol ButtonStyle {
    associatedtype Body:View
    typealias Configuration=ButtonStyleConfiguration
    @ViewBuilder func makeBody(configuration:Self.Configuration)->Self.Body
}

@MainActor public struct PrimitiveButtonStyleConfiguration {
    public struct Label:View {
        private let content:AnyView
        init(_ content:AnyView){self.content=content}
        public var body:some View {content}
    }
    public let label:Label
    private let action:()->Void
    init(label:Label,action:@escaping ()->Void){self.label=label;self.action=action}
    public func trigger(){action()}
}
@MainActor public protocol PrimitiveButtonStyle {
    associatedtype Body:View
    typealias Configuration=PrimitiveButtonStyleConfiguration
    @ViewBuilder func makeBody(configuration:Self.Configuration)->Self.Body
}
public struct PlainButtonStyle:PrimitiveButtonStyle {
    public init(){}
    public func makeBody(configuration:Configuration)->some View {configuration.label}
}
public extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    static var plain:PlainButtonStyle { PlainButtonStyle() }
}
public struct BorderedProminentButtonStyle:PrimitiveButtonStyle {
    public init(){}
    public func makeBody(configuration:Configuration)->some View {configuration.label}
}
public extension PrimitiveButtonStyle where Self == BorderedProminentButtonStyle {
    static var borderedProminent:BorderedProminentButtonStyle { BorderedProminentButtonStyle() }
}

@MainActor struct ButtonPresentation {
    let appearance:Int32
    let body:(AnyView,Bool,@escaping ()->Void)->AnyView
    static var native=ButtonPresentation(appearance:0){label,_,_ in label}
}
@MainActor enum ButtonStyleScope {
    static var current=ButtonPresentation.native
}
