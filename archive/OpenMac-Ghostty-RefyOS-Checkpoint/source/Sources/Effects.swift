public import CoreGraphics
import PackedAppKit

public struct _BlurEffect: ViewModifier {
    public var radius: CoreGraphics.CGFloat
    public var opaque: Bool
    public init(radius: CoreGraphics.CGFloat, opaque: Bool) { self.radius=radius;self.opaque=opaque }
    public func body(content: Content) -> some View {
        EffectHost(base:AnyView(content), effect:.blur(radius.native, opaque))
    }
}

public struct _ClipEffect<S: Shape>: ViewModifier {
    public var shape: S
    public var style: FillStyle
    public init(shape:S, style:FillStyle) {self.shape=shape;self.style=style}
    public func body(content: Content) -> some View {
        EffectHost(base:AnyView(content), effect:.clip(shape, style))
    }
}

public struct _MaskEffect<Mask: View>: ViewModifier {
    public var mask: Mask
    public var alignment: Alignment
    public init(mask:Mask, alignment:Alignment = .center) {self.mask=mask;self.alignment=alignment}
    public func body(content: Content) -> some View {
        EffectHost(base:AnyView(content), effect:.mask(AnyView(mask.frame(maxWidth:.init(Double.infinity),maxHeight:.init(Double.infinity),alignment:alignment))))
    }
}

public extension View {
    func blur(radius:CoreGraphics.CGFloat,opaque:Bool=false) -> some View {
        modifier(_BlurEffect(radius:radius,opaque:opaque))
    }
    func clipShape<S:Shape>(_ shape:S,style:FillStyle = .init()) -> some View {
        modifier(_ClipEffect(shape:shape,style:style))
    }
    func mask<M:View>(alignment:Alignment = .center,@ViewBuilder _ mask:()->M) -> some View {
        modifier(_MaskEffect(mask:mask(),alignment:alignment))
    }
}

@MainActor enum RasterEffect {
    case blur(Double,Bool)
    case clip(any Shape,FillStyle)
    case mask(AnyView)
    case composite(PDSUIComposite)
}

@MainActor struct EffectHost: NSViewRepresentable {
    let base: AnyView
    let effect: RasterEffect

    @MainActor final class Coordinator {
        var base: NSHostingView<AnyView>?
        var mask: NSHostingView<AnyView>?
    }
    func makeCoordinator()->Coordinator { Coordinator() }

    func makeNSView(context:Context)->NSView { pd_sui_effect_create() }
    func updateNSView(_ view:NSView,context:Context) {
        let baseView: NSHostingView<AnyView>
        if let previous = context.coordinator.base {
            previous.rootView = base
            baseView = previous
        } else {
            baseView = NSHostingView(rootView:base)
            context.coordinator.base=baseView
        }
        var radius=0.0,extend:Int32=0,clip:Int32=0,evenOdd:Int32=0,aa:Int32=1
        var pieces:[PDSUIPathElement]=[]
        var maskView:NSHostingView<AnyView>?
        var composite=PDSUIComposite()
        composite.anchorX=0.5;composite.anchorY=0.5;composite.opacity=1
        switch effect {
        case .blur(let amount,let opaque):
            radius=amount;extend=opaque ? 1 : 0
        case .clip(let shape, let style):
            var width=0.0,height=0.0
            pd_sui_shape_size(view,&width,&height)
            pieces=shape.path(in:.init(origin:.init(x:0,y:0),size:.init(width:width,height:height))).pieces
            clip=1;evenOdd=style.isEOFilled ? 1 : 0
            aa=style.isAntialiased ? 1 : 0
        case .composite(let config):composite=config
        case .mask(let root):
            if let previous=context.coordinator.mask {
                previous.rootView=root
                maskView=previous
            } else {
                maskView=NSHostingView(rootView:root)
            }
        }
        context.coordinator.mask=maskView
        pd_sui_effect_content(view,baseView,maskView)
        pd_sui_effect_composite(view,composite)
        pieces.withUnsafeBufferPointer {
            pd_sui_effect_style(view,radius,extend,$0.baseAddress,$0.count,clip,evenOdd,aa)
        }
    }
}
