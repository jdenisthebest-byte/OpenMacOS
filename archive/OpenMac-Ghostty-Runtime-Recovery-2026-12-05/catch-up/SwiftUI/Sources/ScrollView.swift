public import PackedAppKit

public enum Axis:Int8,CaseIterable,Sendable {
    case horizontal=0,vertical=1
    public struct Set:OptionSet,Sendable {
        public let rawValue:Int8
        public init(rawValue:Int8){self.rawValue=rawValue}
        public init(_ axis:Axis){rawValue=1<<axis.rawValue}
        public static let horizontal=Self(.horizontal)
        public static let vertical=Self(.vertical)
    }
}
@MainActor public struct ScrollView<Content:View>:View {
    let axes:Axis.Set
    let showsIndicators:Bool
    let content:Content
    public init(_ axes:Axis.Set = .vertical,showsIndicators:Bool = true,@ViewBuilder content:()->Content) {
        self.axes=axes;self.showsIndicators=showsIndicators;self.content=content()
    }
    public var body:some View {
        let registry=ScrollReadScope.registry
        return GeometryReader { box in
            NativeScroll(content:content,axes:axes,indicators:showsIndicators,
                         width:box.size.width.native,height:box.size.height.native,registry:registry)
        }
    }
}

@MainActor struct NativeScroll<Content:View>:NSViewRepresentable {
    let content:Content
    let axes:Axis.Set
    let indicators:Bool
    let width:Double,height:Double
    let registry:ScrollRegistry?
    final class Holding {
        var host:NSHostingView<Content>?
        weak var registry:ScrollRegistry?
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSScrollView {
        let host=NSHostingView(rootView:content)
        context.coordinator.host=host
        return pd_sui_make_scroll(host)
    }
    func updateNSView(_ scroll:NSScrollView,context:Context) {
        guard let doc=context.coordinator.host else {return}
        doc.rootView=content
        let size=doc.estimatedDocumentSize()
        let w=axes.contains(.horizontal) ? max(width,size.width) : width
        let h=axes.contains(.vertical) ? max(height,size.height) : height
        pd_sui_configure_scroll(scroll,doc,Int32(axes.rawValue),indicators ? 1 : 0,w,h)
        let owner=context.coordinator, key=ObjectIdentifier(owner)
        if owner.registry !== registry {owner.registry?.remove(key);owner.registry=registry}
        registry?.add(key) { [weak scroll,weak doc] id,anchor in
            guard let scroll,let frame=doc?.scrollFrame(id) else {return false}
            pd_sui_scroll_rect(scroll,frame.x,frame.y,frame.w,frame.h,anchor?.x.native ?? -1,anchor?.y.native ?? -1,Int32(axes.rawValue))
            return true
        }
    }
    static func dismantleNSView(_ nsView:NSScrollView,coordinator:Holding) {
        coordinator.registry?.remove(ObjectIdentifier(coordinator))
        coordinator.host=nil
    }
}
