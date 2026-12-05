public import PackedAppKit

@MainActor public struct NSViewRepresentableContext<Representable: NSViewRepresentable> {
    public let coordinator: Representable.Coordinator
    fileprivate init(coordinator:Representable.Coordinator) { self.coordinator=coordinator }
}

@MainActor public protocol NSViewRepresentable: View where Body == Never {
    associatedtype NSViewType: NSView
    associatedtype Coordinator = Void
    typealias Context = NSViewRepresentableContext<Self>
    func makeNSView(context:Context)->NSViewType
    func updateNSView(_ nsView:NSViewType,context:Context)
    func makeCoordinator()->Coordinator
    static func dismantleNSView(_ nsView:NSViewType,coordinator:Coordinator)
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:NSViewType,context:Context)->CGSize?
    static func _layoutOptions(_ nsView:NSViewType)->_PlatformViewRepresentableLayoutOptions
    func _identifiedViewTree(in nsView:NSViewType)->_IdentifiedViewTree
    func _overrideLayoutTraits(_ traits:inout _LayoutTraits,for nsView:NSViewType)
    func _overrideSizeThatFits(_ size:inout CGSize,in proposal:_ProposedSize,nsView:NSViewType)
    static func _modifyBridgedViewInputs(_ inputs:inout _ViewInputs)
    static var _invalidatesSizeOnConstraintChanges:Bool {get}
}

public extension NSViewRepresentable where Coordinator == Void {
    func makeCoordinator() {}
}
public extension NSViewRepresentable {
    var body:Never { preconditionFailure("NSViewRepresentable is hosted by its AppKit view") }
    static func dismantleNSView(_ nsView:NSViewType,coordinator:Coordinator) {}
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:NSViewType,context:Context)->CGSize? {nil}
    static func _layoutOptions(_ nsView:NSViewType)->_PlatformViewRepresentableLayoutOptions {
        _invalidatesSizeOnConstraintChanges ? .invalidatesSizeOnConstraintChanges : []
    }
    func _identifiedViewTree(in nsView:NSViewType)->_IdentifiedViewTree {.init(identifier:ObjectIdentifier(nsView))}
    func _overrideLayoutTraits(_ traits:inout _LayoutTraits,for nsView:NSViewType) {
        var w=0.0,h=0.0
        pd_sui_shape_size(nsView,&w,&h)
        if w>0 && h>0 {traits.measured=CGSize(width:w,height:h)}
    }
    func _overrideSizeThatFits(_ size:inout CGSize,in proposal:_ProposedSize,nsView:NSViewType) {
        if let width=proposal.width,width.native.isFinite {size.width = .init(Swift.min(size.width.native,width.native))}
        if let height=proposal.height,height.native.isFinite {size.height = .init(Swift.min(size.height.native,height.native))}
    }
    static func _modifyBridgedViewInputs(_ inputs:inout _ViewInputs) {inputs.platformView=true}
    static var _invalidatesSizeOnConstraintChanges:Bool {false}
    static func _makeView(view:_GraphValue<Self>,inputs:_ViewInputs)->_ViewOutputs {
        var shaped=inputs
        _modifyBridgedViewInputs(&shaped)
        return .init(view:AnyView(view.value),inputs:shaped)
    }
    static func _makeViewList(view:_GraphValue<Self>,inputs:_ViewListInputs)->_ViewListOutputs {
        .init([_makeView(view:view,inputs:inputs.base)])
    }
    static func _viewListCount(inputs:_ViewListCountInputs)->Int? {1}
}

@MainActor protocol MountedAppKitView: AnyObject {
    var native: NSView { get }
    func fittedSize(_ width:Double,_ height:Double)->CGSize?
    func dismantle()
}
@MainActor private final class Mounted<R:NSViewRepresentable>:MountedAppKitView {
    private let view:R.NSViewType
    private let context:NSViewRepresentableContext<R>
    private var alive=true
    private var representable:R
    init(_ representable:R) {
        self.representable=representable
        let c=NSViewRepresentableContext<R>(coordinator:representable.makeCoordinator())
        context=c
        view=representable.makeNSView(context:c)
    }
    var native:NSView {view}
    func update(from r:R) {if alive {representable=r;r.updateNSView(view,context:context)}}
    func fittedSize(_ width:Double,_ height:Double)->CGSize? {
        guard alive else {return nil}
        return representable.sizeThatFits(.init(width:.init(width),height:.init(height)),nsView:view,context:context)
    }
    func dismantle() {
        guard alive else {return}
        alive=false
        R.dismantleNSView(view,coordinator:context.coordinator)
    }
}

@MainActor struct AppKitViewPlan {
    let type:ObjectIdentifier
    private let representable:any NSViewRepresentable
    init<R:NSViewRepresentable>(_ r:R) {
        type=ObjectIdentifier(R.self)
        representable=r
    }
    func make()->any MountedAppKitView { build(representable) }
    private func build<R:NSViewRepresentable>(_ r:R)->any MountedAppKitView {Mounted(r)}
    func update(_ mounted:any MountedAppKitView) {apply(representable,mounted)}
    private func apply<R:NSViewRepresentable>(_ r:R,_ mounted:any MountedAppKitView) {(mounted as? Mounted<R>)?.update(from:r)}
}
