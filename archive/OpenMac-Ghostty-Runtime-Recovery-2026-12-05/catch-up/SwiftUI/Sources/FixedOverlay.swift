public struct _FixedSizeLayout:ViewModifier {
    public let horizontal:Bool
    public let vertical:Bool
    public init(horizontal:Bool,vertical:Bool){self.horizontal=horizontal;self.vertical=vertical}
    public func body(content:Content)->some View {
        FixedSizeScope(content:content,horizontal:horizontal,vertical:vertical)
    }
}
public struct _OverlayModifier<Overlay:View>:ViewModifier {
    public var overlay:Overlay
    public var alignment:Alignment
    public init(overlay:Overlay,alignment:Alignment){self.overlay=overlay;self.alignment=alignment}
    public func body(content:Content)->some View {
        FrontOverlayScope(base:content,overlay:overlay,alignment:alignment)
    }
}
public extension View {
    func fixedSize(horizontal:Bool,vertical:Bool)->some View {
        modifier(_FixedSizeLayout(horizontal:horizontal,vertical:vertical))
    }
    func fixedSize()->some View {fixedSize(horizontal:true,vertical:true)}
    func overlay<Overlay:View>(_ overlay:Overlay,alignment:Alignment = .center)->some View {
        modifier(_OverlayModifier(overlay:overlay,alignment:alignment))
    }
    func overlay<Overlay:View>(alignment:Alignment = .center,@ViewBuilder content:()->Overlay)->some View {
        overlay(content(),alignment:alignment)
    }
}
