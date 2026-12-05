import PackedAppKit

public struct AccessibilityTraits:OptionSet,Sendable {
    public var rawValue:UInt64
    public init(rawValue:UInt64){self.rawValue=rawValue}
    public static var isButton:Self {.init(rawValue:1)}
    public static var isStaticText:Self {.init(rawValue:2)}
    public static var updatesFrequently:Self {.init(rawValue:4)}
}
public enum AccessibilityAdjustmentDirection:Sendable {case increment,decrement}
public struct AccessibilityChildBehavior:Equatable,Sendable {
    fileprivate let code:Int32
    public static var ignore:Self {.init(code:0)}
    public static var combine:Self {.init(code:1)}
    public static var contain:Self {.init(code:2)}
}
public struct AccessibilityAttachmentModifier:ViewModifier {
    fileprivate var label:String?,hint:String?,value:String?
    fileprivate var traits:AccessibilityTraits=[]
    fileprivate var hidden:Bool=false
    fileprivate var behavior:AccessibilityChildBehavior = .ignore
    fileprivate var adjustment:((AccessibilityAdjustmentDirection)->Void)?
    public func body(content:Content)->some View {AccessibilityHost(node:AnyView(content),modifier:self)}
}
public extension View {
    func accessibilityLabel(_ label:LocalizedStringKey)->ModifiedContent<Self,AccessibilityAttachmentModifier> {
        modifier(.init(label:label.key))
    }
    func accessibilityLabel<S:StringProtocol>(_ label:S)->ModifiedContent<Self,AccessibilityAttachmentModifier> {
        modifier(.init(label:String(label)))
    }
    func accessibilityHidden(_ hidden:Bool)->ModifiedContent<Self,AccessibilityAttachmentModifier> {
        modifier(.init(hidden:hidden))
    }
    func accessibilityAddTraits(_ traits:AccessibilityTraits)->ModifiedContent<Self,AccessibilityAttachmentModifier> {
        modifier(.init(traits:traits))
    }
    func accessibilityElement(children:AccessibilityChildBehavior)->some View {modifier(AccessibilityAttachmentModifier(behavior:children))}
}
public extension ModifiedContent where Modifier==AccessibilityAttachmentModifier {
    @MainActor private func modify(_ f:(inout Modifier)->Void)->Self {
        var copy=self;f(&copy.modifier);return copy
    }
    @MainActor func accessibilityHint(_ label:LocalizedStringKey)->Self {modify{$0.hint=label.key}}
    @MainActor func accessibilityHint<S:StringProtocol>(_ label:S)->Self {modify{$0.hint=String(label)}}
    @MainActor func accessibilityLabel<S:StringProtocol>(_ label:S)->Self {modify{$0.label=String(label)}}
    @MainActor func accessibilityValue(_ label:LocalizedStringKey)->Self {modify{$0.value=label.key}}
    @MainActor func accessibilityValue<S:StringProtocol>(_ label:S)->Self {modify{$0.value=String(label)}}
    @MainActor func accessibilityAddTraits(_ traits:AccessibilityTraits)->Self {modify{$0.traits.formUnion(traits)}}
    @MainActor func accessibilityAdjustableAction(_ handler:@escaping (AccessibilityAdjustmentDirection)->Void)->Self {modify{$0.adjustment=handler}}
}
@MainActor private struct AccessibilityHost:NSViewRepresentable {
    let node:AnyView
    let modifier:AccessibilityAttachmentModifier
    @MainActor final class Coordinator {
        var hosted:NSHostingView<AnyView>?
        var adjustment:((AccessibilityAdjustmentDirection)->Void)?
    }
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeNSView(context:Context)->NSView {pd_sui_accessibility_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let c=context.coordinator
        if let hosted=c.hosted {hosted.rootView=node}
        else {c.hosted=NSHostingView(rootView:node)}
        c.adjustment=modifier.adjustment
        pd_sui_accessibility_content(view,c.hosted)
        optionalCString(modifier.label) { label in
            optionalCString(modifier.hint) {hint in
                optionalCString(modifier.value) {value in
                    pd_sui_accessibility_style(view,label,hint,value,modifier.traits.rawValue,
                        modifier.hidden ? 1 : 0,modifier.behavior.code,
                        c.adjustment != nil ? Unmanaged.passUnretained(c).toOpaque() : nil) {raw,step in
                        MainActor.assumeIsolated {
                            Unmanaged<Coordinator>.fromOpaque(raw).takeUnretainedValue().adjustment?(step>0 ? .increment : .decrement)
                        }
                    }
                }
            }
        }
    }
    static func dismantleNSView(_ view:NSView,coordinator:Coordinator) {
        pd_sui_accessibility_style(view,nil,nil,nil,0,1,0,nil,nil)
        pd_sui_accessibility_content(view,nil)
        coordinator.hosted=nil;coordinator.adjustment=nil
    }
}
private func optionalCString<T>(_ str:String?,_ body:(UnsafePointer<CChar>?)->T)->T {
    guard let str else {return body(nil)}
    return str.withCString {body($0)}
}
