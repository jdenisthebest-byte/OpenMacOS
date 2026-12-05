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
}

public extension NSViewRepresentable where Coordinator == Void {
    func makeCoordinator() {}
}
public extension NSViewRepresentable {
    var body:Never { preconditionFailure("NSViewRepresentable is hosted by its AppKit view") }
    static func dismantleNSView(_ nsView:NSViewType,coordinator:Coordinator) {}
}

@MainActor protocol MountedAppKitView: AnyObject {
    var native: NSView { get }
    func dismantle()
}
@MainActor private final class Mounted<R:NSViewRepresentable>:MountedAppKitView {
    private let view:R.NSViewType
    private let context:NSViewRepresentableContext<R>
    private var alive=true
    init(_ representable:R) {
        let c=NSViewRepresentableContext<R>(coordinator:representable.makeCoordinator())
        context=c
        view=representable.makeNSView(context:c)
    }
    var native:NSView {view}
    func update(from r:R) {if alive {r.updateNSView(view,context:context)}}
    func dismantle() {
        guard alive else {return}
        alive=false
        R.dismantleNSView(view,coordinator:context.coordinator)
    }
}

@MainActor struct AppKitViewPlan {
    let type:ObjectIdentifier
    let make:()->any MountedAppKitView
    let update:(any MountedAppKitView)->Void
    init<R:NSViewRepresentable>(_ r:R) {
        type=ObjectIdentifier(R.self)
        make={Mounted<R>(r)}
        update={($0 as? Mounted<R>)?.update(from:r)}
    }
}
