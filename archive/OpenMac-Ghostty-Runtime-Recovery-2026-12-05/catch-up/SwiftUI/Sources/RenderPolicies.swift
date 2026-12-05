import PackedAppKit

public protocol TextSelectability:Sendable {static var isEnabled:Bool {get}}
public struct EnabledTextSelectability:TextSelectability {
    public init(){}
    public static var isEnabled:Bool {true}
}
public struct DisabledTextSelectability:TextSelectability {
    public init(){}
    public static var isEnabled:Bool {false}
}
public extension TextSelectability where Self==EnabledTextSelectability {
    static var enabled:Self {.init()}
}
public extension TextSelectability where Self==DisabledTextSelectability {
    static var disabled:Self {.init()}
}
private enum SelectabilityEnvironment:EnvironmentKey {static let defaultValue=false}
extension EnvironmentValues {
    var nativeTextSelectable:Bool {
        get {self[SelectabilityEnvironment.self]}
        set {self[SelectabilityEnvironment.self]=newValue}
    }
}
public struct _ForegroundStyleModifier<S:ShapeStyle>:ViewModifier {
    public var style:S
    public init(style:S){self.style=style}
    public func body(content:Content)->some View {
        content.environment(\.foregroundColor,style.resolveColor())
    }
}
public struct _BackgroundStyleModifier<S:ShapeStyle>:ViewModifier {
    public var style:S
    public init(style:S){self.style=style}
    public func body(content:Content)->some View {
        content.background(Rectangle().fill(style),alignment:.center)
    }
}
public struct _AllowsHitTestingModifier:ViewModifier {
    public var isEnabled:Bool
    public init(isEnabled:Bool){self.isEnabled=isEnabled}
    public func body(content:Content)->some View {NativeHitPolicy(base:AnyView(content),allowed:isEnabled)}
}
@MainActor private struct NativeHitPolicy:NSViewRepresentable {
    let base:AnyView
    let allowed:Bool
    final class Holding {var content:NSHostingView<AnyView>?}
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSView {pd_sui_interaction_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let holder=context.coordinator
        if let child=holder.content {child.rootView=base}
        else {holder.content=NSHostingView(rootView:base)}
        pd_sui_interaction_attach(view,holder.content)
        pd_sui_interaction_allow(view,allowed ? 1 : 0)
    }
    static func dismantleNSView(_ view:NSView,coordinator:Holding) {
        pd_sui_interaction_attach(view,nil);coordinator.content=nil
    }
}
public extension View {
    func textSelection<S:TextSelectability>(_ value:S)->some View {environment(\.nativeTextSelectable,S.isEnabled)}
    func foregroundStyle<S:ShapeStyle>(_ style:S)->some View {modifier(_ForegroundStyleModifier(style:style))}
    func backgroundStyle<S:ShapeStyle>(_ style:S)->some View {modifier(_BackgroundStyleModifier(style:style))}
    func allowsHitTesting(_ enabled:Bool)->some View {modifier(_AllowsHitTestingModifier(isEnabled:enabled))}
}
