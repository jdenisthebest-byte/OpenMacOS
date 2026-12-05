public import CoreGraphics
import PackedAppKit

public struct _AnimationModifier<Value:Equatable>:ViewModifier {
    public var animation:Animation?
    public var value:Value
    public init(animation:Animation?,value:Value) {self.animation=animation;self.value=value}
    public func body(content:Content)->some View {
        NativeAnimationScope(content:AnyView(content),value:value,animation:animation)
    }
}
@MainActor private struct NativeAnimationScope<Value:Equatable>:NSViewRepresentable {
    let content:AnyView
    let value:Value
    let animation:Animation?
    final class Holding {var value:Value?}
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSHostingView<AnyView> {NSHostingView(rootView:content)}
    func updateNSView(_ view:NSHostingView<AnyView>,context:Context) {
        let previously=context.coordinator.value
        context.coordinator.value=value
        if let previously, previously != value {withAnimation(animation) {view.rootView=content}}
        else {view.rootView=content}
    }
}
public enum ContentMode:Sendable {case fit,fill}
public struct _AspectRatioLayout:ViewModifier {
    public var aspectRatio:CoreGraphics.CGFloat?
    public var contentMode:ContentMode
    public init(aspectRatio:CoreGraphics.CGFloat?,contentMode:ContentMode) {
        self.aspectRatio=aspectRatio;self.contentMode=contentMode
    }
    public func body(content:Content)->some View {
        AspectScope(content:content,ratio:aspectRatio?.native,mode:contentMode)
    }
}
public extension View {
    func animation<Value:Equatable>(_ animation:Animation?,value:Value)->some View {
        modifier(_AnimationModifier(animation:animation,value:value))
    }
    func aspectRatio(_ aspectRatio:CoreGraphics.CGFloat?=nil,contentMode:ContentMode)->some View {
        modifier(_AspectRatioLayout(aspectRatio:aspectRatio,contentMode:contentMode))
    }
}
