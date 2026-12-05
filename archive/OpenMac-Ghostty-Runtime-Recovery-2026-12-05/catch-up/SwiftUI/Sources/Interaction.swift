public import PackedAppKit

public struct _HoverRegionModifier:ViewModifier {
    public var action:(Bool)->Void
    public init(action:@escaping (Bool)->Void){self.action=action}
    public func body(content:Content)->some View {InteractionHost(node:AnyView(content),hover:action,shape:nil,evenOdd:false)}
}
public struct _ContentShapeModifier<S:Shape>:ViewModifier {
    public var shape:S
    public var eoFill:Bool
    public init(shape:S,eoFill:Bool){self.shape=shape;self.eoFill=eoFill}
    public func body(content:Content)->some View {InteractionHost(node:AnyView(content),hover:nil,shape:shape,evenOdd:eoFill)}
}
public struct _ValueActionModifier<Value:Equatable>:ViewModifier {
    public var value:Value
    public var action:(Value)->Void
    public init(value:Value,action:@escaping (Value)->Void){self.value=value;self.action=action}
    public func body(content:Content)->some View {ValueObserver(node:AnyView(content),value:value,action:action)}
}
@MainActor private struct ValueObserver<Value:Equatable>:NSViewRepresentable {
    let node:AnyView
    let value:Value
    let action:(Value)->Void
    @MainActor final class Holding {
        var previous:Value?
        var generation=0
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSHostingView<AnyView> {NSHostingView(rootView:node)}
    func updateNSView(_ view:NSHostingView<AnyView>,context:Context) {
        let holding=context.coordinator
        let old=holding.previous
        holding.previous=value
        view.rootView=node
        guard let old,old != value else {return}
        holding.generation &+= 1
        let expected=holding.generation
        Task { @MainActor [weak holding] in
            if holding?.generation==expected {action(value)}
        }
    }
    static func dismantleNSView(_ view:NSHostingView<AnyView>,coordinator:Holding) {
        coordinator.generation &+= 1;coordinator.previous=nil
    }
}
@MainActor private struct InteractionHost:NSViewRepresentable {
    let node:AnyView
    let hover:((Bool)->Void)?
    let shape:(any Shape)?
    let evenOdd:Bool
    @MainActor final class Holding {
        var child:NSHostingView<AnyView>?
        var handler:((Bool)->Void)?
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSView {pd_sui_interaction_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let holder=context.coordinator
        if let child=holder.child {child.rootView=node}
        else {holder.child=NSHostingView(rootView:node)}
        pd_sui_interaction_attach(view,holder.child)
        holder.handler=hover
        if hover != nil {
            pd_sui_interaction_hover(view,Unmanaged.passUnretained(holder).toOpaque()) {raw,state in
                MainActor.assumeIsolated {
                    Unmanaged<Holding>.fromOpaque(raw).takeUnretainedValue().handler?(state != 0)
                }
            }
        } else {pd_sui_interaction_hover(view,nil,nil)}
        if let shape {
            var width=0.0,height=0.0
            pd_sui_shape_size(view,&width,&height)
            let path=shape.path(in:.init(origin:.init(x:0,y:0),size:.init(width:width,height:height))).pieces
            path.withUnsafeBufferPointer {pd_sui_interaction_shape(view,$0.baseAddress,$0.count,evenOdd ? 1 : 0)}
        } else {pd_sui_interaction_shape(view,nil,0,0)}
    }
    static func dismantleNSView(_ view:NSView,coordinator:Holding) {
        pd_sui_interaction_hover(view,nil,nil);pd_sui_interaction_attach(view,nil)
        coordinator.child=nil;coordinator.handler=nil
    }
}
public extension View {
    func onHover(perform action:@escaping (Bool)->Void)->some View {modifier(_HoverRegionModifier(action:action))}
    func contentShape<S:Shape>(_ shape:S,eoFill:Bool=false)->some View {modifier(_ContentShapeModifier(shape:shape,eoFill:eoFill))}
    func onChange<V:Equatable>(of value:V,perform action:@escaping (V)->Void)->some View {modifier(_ValueActionModifier(value:value,action:action))}
}

public protocol _ViewTraitKey {
    associatedtype Value
    static var defaultValue:Value {get}
}
extension ZIndexTraitKey:_ViewTraitKey {}
public struct _TraitWritingModifier<Trait:_ViewTraitKey>:ViewModifier {
    public let value:Trait.Value
    public init(value:Trait.Value){self.value=value}
    public func body(content:Content)->some View {
        if Trait.self==ZIndexTraitKey.self,let index=value as? Double {
            TagTraitScope(content:AnyView(content.zIndex(index)),key:ObjectIdentifier(Trait.self),value:value)
        } else {
            TagTraitScope(content:AnyView(content),key:ObjectIdentifier(Trait.self),value:value)
        }
    }
}
