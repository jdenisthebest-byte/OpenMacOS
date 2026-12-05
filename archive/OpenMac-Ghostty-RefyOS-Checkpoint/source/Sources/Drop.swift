import PackedAppKit
public import UniformTypeIdentifiers

public enum DropOperation: Sendable {
    case cancel, forbidden, copy, move
}
public struct DropProposal: Sendable {
    public let operation: DropOperation
    public init(operation:DropOperation) {self.operation=operation}
}

public struct DropInfo {
    public var location: PackedAppKit.CGPoint
    fileprivate var provider: NSItemProvider?
    private static let textTypes: Set<String> = ["public.utf8-plain-text","public.plain-text","public.text","public.data","public.item"]
    public func hasItemsConforming(to types:[UTType]) -> Bool {
        provider != nil && types.contains {Self.textTypes.contains($0.identifier)}
    }
    public func itemProviders(for types:[UTType]) -> [NSItemProvider] {
        guard let provider,hasItemsConforming(to:types) else {return []}
        return [provider]
    }
}

@MainActor public protocol DropDelegate {
    func validateDrop(info:DropInfo) -> Bool
    func dropEntered(info:DropInfo)
    func dropUpdated(info:DropInfo) -> DropProposal?
    func dropExited(info:DropInfo)
    func performDrop(info:DropInfo) -> Bool
}
public extension DropDelegate {
    func validateDrop(info:DropInfo)->Bool {true}
    func dropEntered(info:DropInfo){}
    func dropUpdated(info:DropInfo)->DropProposal? {nil}
    func dropExited(info:DropInfo){}
}

public extension View {
    func onDrop(of supportedContentTypes:[UTType],delegate:any DropDelegate)->some View {
        PasteboardDropHost(base:AnyView(self),types:supportedContentTypes,delegate:delegate)
    }
}
@MainActor private struct PasteboardDropHost:NSViewRepresentable {
    let base:AnyView
    let types:[UTType]
    let delegate:any DropDelegate
    final class Coordinator {
        var child:NSHostingView<AnyView>?
        var configuration:PasteboardDropHost
        var accepted=false
        init(_ value:PasteboardDropHost) {configuration=value}
        @MainActor func event(phase:Int32,_ x:Double,_ y:Double,_ provider:NSItemProvider?)->UInt32 {
            let info=DropInfo(location:.init(x:x,y:y),provider:provider)
            let delegate=configuration.delegate
            switch phase {
            case 0:
                accepted=info.hasItemsConforming(to:configuration.types) && delegate.validateDrop(info:info)
                if accepted {delegate.dropEntered(info:info)}
                return accepted ? 1 : 0
            case 1: 
                guard accepted else {return 0}
                switch delegate.dropUpdated(info:info)?.operation ?? .copy {
                case .cancel,.forbidden:return 0
                case .copy:return 1
                case .move:return 16
                }
            case 2:
                if accepted {delegate.dropExited(info:info)}
                accepted=false
            case 3:
                defer {accepted=false}
                return accepted && delegate.performDrop(info:info) ? 1 : 0
            default:break
            }
            return 0
        }
    }
    func makeCoordinator()->Coordinator {Coordinator(self)}
    func makeNSView(context:Context)->NSView {pd_sui_drop_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let coordinator=context.coordinator
        coordinator.configuration=self
        if let child=coordinator.child {child.rootView=base}
        else {coordinator.child=NSHostingView(rootView:base)}
        pd_sui_drop_configure(view,coordinator.child,Unmanaged.passUnretained(coordinator).toOpaque()) {raw,phase,x,y,provider in
            MainActor.assumeIsolated {
                Unmanaged<Coordinator>.fromOpaque(raw).takeUnretainedValue().event(phase:phase,x,y,provider)
            }
        }
    }
    static func dismantleNSView(_ view:NSView,coordinator:Coordinator) {
        pd_sui_drop_configure(view,nil,nil,nil)
        coordinator.child=nil
    }
}
