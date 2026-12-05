public import PackedAppKit
public import CoreGraphics

extension Color:View {
    public var body:_ShapeView<Rectangle,Color> {Rectangle().fill(self)}
}
public extension Color {
    enum RGBColorSpace:Sendable {case sRGB,sRGBLinear,displayP3}
    static var clear:Self {.init(red:0,green:0,blue:0,opacity:0)}
    static var cyan:Self {.init(red:0,green:1,blue:1)}
    static var gray:Self {.init(red:0.5,green:0.5,blue:0.5)}
    static var orange:Self {.init(red:1,green:0.5,blue:0)}
    static var yellow:Self {.init(red:1,green:1,blue:0)}
    static var accentColor:Self {Color(nsColor:pd_sui_system_color(0))}
    static var primary:Self {Color(nsColor:pd_sui_system_color(1))}
    static var secondary:Self {Color(nsColor:pd_sui_system_color(2))}
    init(nsColor:NSColor) {
        var rgba=[0.0,0.0,0.0,1.0]
        rgba.withUnsafeMutableBufferPointer { if let ptr=$0.baseAddress {_=pd_sui_native_color(nsColor,ptr)} }
        self.init(red:rgba[0],green:rgba[1],blue:rgba[2],opacity:rgba[3])
    }
    init(_ nsColor:NSColor){self.init(nsColor:nsColor)}
    init(_ rgb:RGBColorSpace,red:Double,green:Double,blue:Double,opacity:Double=1) {
        func transform(_ c:Double)->Double {
            guard rgb == .sRGBLinear,c>0,c.isFinite else {return c}
            return c<=0.0031308 ? 12.92*c : 1.055*pd_sui_pow(c,1/2.4)-0.055
        }
        self.init(red:transform(red),green:transform(green),blue:transform(blue),opacity:opacity)
    }
    init(_ rgb:RGBColorSpace,white:Double,opacity:Double=1) {
        self.init(rgb,red:white,green:white,blue:white,opacity:opacity)
    }
    init(hue:Double,saturation:Double,brightness:Double,opacity:Double=1) {
        let h=(hue.isFinite ? hue-hue.rounded(.down) : 0)*6
        let s=max(0,min(1,saturation)),v=max(0,min(1,brightness))
        let i=Int(h),f=h-Double(i),p=v*(1-s),q=v*(1-f*s),t=v*(1-(1-f)*s)
        let result:(Double,Double,Double)
        switch i {case 0:result=(v,t,p);case 1:result=(q,v,p);case 2:result=(p,v,t)
        case 3:result=(p,q,v);case 4:result=(t,p,v);default:result=(v,p,q)}
        self.init(red:result.0,green:result.1,blue:result.2,opacity:opacity)
    }
}
public extension NSColor {
    convenience init(_ color:Color) {
        let c=color.channels
        self.init(pureDarwinRed:c[0],green:c[1],blue:c[2],alpha:c[3])
    }
}
public struct Toggle<Label:View>:View {
    let text:String
    let isOn:Binding<Bool>
    public var body:some View {NativeToggle(label:text,binding:isOn)}
}
public extension Toggle where Label==Text {
    init(_ title:LocalizedStringKey,isOn:Binding<Bool>) {
        self.init(text:title.key,isOn:isOn)
    }
}
@MainActor private struct NativeToggle:NSViewRepresentable {
    let label:String
    let binding:Binding<Bool>
    @MainActor final class Holding {var binding:Binding<Bool>?}
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSView {pd_sui_toggle_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let keeper=context.coordinator
        keeper.binding=binding
        label.withCString {
            pd_sui_toggle_configure(view,$0,binding.wrappedValue ? 1 : 0,Unmanaged.passUnretained(keeper).toOpaque()) {raw,value in
                MainActor.assumeIsolated {
                    Unmanaged<Holding>.fromOpaque(raw).takeUnretainedValue().binding?.wrappedValue=value != 0
                }
            }
        }
    }
    static func dismantleNSView(_ view:NSView,coordinator:Holding) {
        pd_sui_toggle_configure(view,"",0,nil,nil);coordinator.binding=nil
    }
}
public struct Divider:View {
    public init(){}
    public var body:some View {Rectangle().fill(Color.gray.opacity(0.4)).frame(height:1)}
}
public struct Material:ShapeStyle {
    private let alpha:Double
    public static var regular:Self {.init(alpha:0.76)}
    public static var ultraThin:Self {.init(alpha:0.32)}
    public func resolveColor()->Color {.init(red:0.87,green:0.87,blue:0.89,opacity:alpha)}
}
@MainActor private struct NativeFocusable: NSViewRepresentable {
    let content:AnyView
    let enabled:Bool
    final class Holding {var child:NSHostingView<AnyView>?}
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSView {pd_sui_interaction_create()}
    func updateNSView(_ view:NSView,context:Context) {
        if let child=context.coordinator.child {child.rootView=content}
        else {context.coordinator.child=NSHostingView(rootView:content)}
        pd_sui_interaction_attach(view,context.coordinator.child)
        pd_sui_interaction_focus(view,enabled ? 1 : 0)
    }
}
public extension View {
    func focusable(_ isFocusable:Bool=true)->some View {NativeFocusable(content:AnyView(self),enabled:isFocusable)}
}
