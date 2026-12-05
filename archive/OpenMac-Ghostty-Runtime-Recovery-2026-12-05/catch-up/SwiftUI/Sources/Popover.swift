public import PackedAppKit
import CoreGraphics

public struct Anchor<Value> {
    public struct Source {
        internal let rectangle:PackedAppKit.CGRect?
        internal let point:UnitPoint?
    }
}
public extension Anchor.Source where Value==PackedAppKit.CGRect {
    static var bounds:Self {.init(rectangle:nil,point:nil)}
    static func rect(_ value:PackedAppKit.CGRect)->Self {.init(rectangle:value,point:nil)}
}
public enum PopoverAttachmentAnchor {
    case rect(Anchor<PackedAppKit.CGRect>.Source)
    case point(UnitPoint)
}
@MainActor private final class PopoverCloseBox {
    var action:(()->Void)?
}
private func popoverClosed(_ raw:UnsafeMutableRawPointer) {
    let pointer=UInt(bitPattern:raw)
    MainActor.assumeIsolated {
        guard let opaque=UnsafeMutableRawPointer(bitPattern:pointer) else {return}
        let box=Unmanaged<PopoverCloseBox>.fromOpaque(opaque).takeUnretainedValue()
        Task { @MainActor [weak box] in box?.action?() }
    }
}
@MainActor private struct NativePopover<Base:View,Panel:View>:NSViewRepresentable {
    let base:Base
    let presented:Binding<Bool>
    let anchor:PopoverAttachmentAnchor
    let edge:Edge
    var isDetachable:Bool = false
    let panel:()->Panel
    @MainActor final class StateBox {
        var base:NSHostingView<Base>?
        var panel:NSHostingView<Panel>?
        var binding:Binding<Bool>?
        var untilVisible:TimelineTimer?
        var show:(()->Bool)?
        var tries=0
        lazy var box=TimelineTickBox()
        lazy var closeBox:PopoverCloseBox = {
            let close=PopoverCloseBox()
            close.action={ [weak self] in self?.binding?.wrappedValue=false }
            return close
        }()
        func schedule() {
            untilVisible?.cancel()
            untilVisible=TimelineTimer(after:0.05,box:box)
        }
        func cancel() {
            untilVisible?.cancel();untilVisible=nil
            show=nil;box.tick=nil;tries=0
        }
    }
    func makeCoordinator()->StateBox {StateBox()}
    func makeNSView(context:Context)->NSView {pd_sui_popover_anchor()}
    func updateNSView(_ view:NSView,context:Context) {
        let c=context.coordinator
        if let baseView=c.base {baseView.rootView=base}
        else {c.base=NSHostingView(rootView:base)}
        pd_sui_popover_attach(view,c.base)
        pd_sui_popover_set_detachable(view,isDetachable)
        c.binding=presented
        guard presented.wrappedValue else {c.cancel();pd_sui_close_popover(view);c.panel=nil;return}
        let child=panel()
        if let previous=c.panel {previous.rootView=child}
        else {c.panel=NSHostingView(rootView:child)}
        guard let host=c.panel else {return}
        let size=host.estimatedDocumentSize()
        let nativeEdge:Int32
        switch edge {case .leading:nativeEdge=0;case .bottom:nativeEdge=1;case .trailing:nativeEdge=2;case .top:nativeEdge=3}
        let rect:PackedAppKit.CGRect?
        switch anchor {
        case .rect(let source):rect=source.rectangle
        case .point(let point):
            var w=0.0,h=0.0
            pd_sui_shape_size(view,&w,&h)
            rect = .init(origin:.init(x:w*point.x.native,y:h*(1-point.y.native)),size:.init(width:1,height:1))
        }
        c.cancel()
        c.show={ [weak c,weak view,weak host] in
            guard let c,let view,let host,c.binding?.wrappedValue==true else {return true}
            let shown=pd_sui_show_popover(view,host,max(1,size.width),max(1,size.height),nativeEdge,
                rect?.origin.x.native ?? 0,rect?.origin.y.native ?? 0,rect?.size.width.native ?? 0,rect?.size.height.native ?? 0,
                Unmanaged.passUnretained(c.closeBox).toOpaque(),popoverClosed)
            return shown==1
        }
        c.box.tick={ [weak c] in
            guard let c else{return}
            c.tries+=1
            if c.show?()==false && c.tries<50 {c.schedule()} else {c.cancel()}
        }
        if c.show?()==false {c.schedule()} else {c.cancel()}
    }
    static func dismantleNSView(_ view:NSView,coordinator:StateBox) {
        coordinator.cancel();coordinator.binding=nil
        pd_sui_close_popover(view);pd_sui_popover_attach(view,nil)
        coordinator.base=nil;coordinator.panel=nil
    }
}
public extension View {
    func popoverCore<Content:View>(isPresented:Binding<Bool>,attachmentAnchor:PopoverAttachmentAnchor,
                                   arrowEdges:Edge.Set?,isDetachable:Bool,
                                   @ViewBuilder content:@escaping ()->Content)->some View {
        let edge = [Edge.top,.bottom,.trailing,.leading].first { arrowEdges?.contains(.init($0)) ?? true } ?? .top
        return NativePopover(base:self,presented:isPresented,anchor:attachmentAnchor,
                             edge:edge,isDetachable:isDetachable,panel:content)
    }
    func popover<Content:View>(isPresented:Binding<Bool>,attachmentAnchor:PopoverAttachmentAnchor = .rect(.bounds),
                               arrowEdge:Edge = .top,@ViewBuilder content:@escaping ()->Content)->some View {
        NativePopover(base:self,presented:isPresented,anchor:attachmentAnchor,edge:arrowEdge,panel:content)
    }
}
