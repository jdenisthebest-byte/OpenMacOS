public import CoreGraphics
import PackedAppKit

@frozen public struct Angle: Sendable,Comparable {
    public var radians:Double
    public init(radians:Double) {self.radians=radians}
    public init(degrees:Double){radians=degrees * .pi / 180}
    public static func radians(_ radians:Double)->Self {.init(radians:radians)}
    public static func degrees(_ degrees:Double)->Self {.init(degrees:degrees)}
    public static var zero:Self {.init(radians:0)}
    public var degrees:Double {get{radians * 180 / .pi}set{radians=newValue * .pi / 180}}
    public static func <(lhs:Self,rhs:Self)->Bool {lhs.radians<rhs.radians}
}
private func compositeBody(_ content:AnyView,_ config:(inout PDSUIComposite)->Void)->EffectHost {
    var settings=PDSUIComposite()
    settings.opacity=1;settings.anchorX=0.5;settings.anchorY=0.5
    config(&settings)
    return EffectHost(base:content,effect:.composite(settings))
}
public struct _OffsetEffect:ViewModifier {
    public var offset:PackedAppKit.CGSize
    public init(offset:PackedAppKit.CGSize){self.offset=offset}
    public func body(content:Content)->some View {
        compositeBody(AnyView(content)) {$0.offsetX=offset.width.native;$0.offsetY=offset.height.native}
    }
}
public struct _OpacityEffect:ViewModifier {
    public var opacity:Double
    public init(opacity:Double){self.opacity=opacity}
    public func body(content:Content)->some View {
        compositeBody(AnyView(content)) {$0.opacity=opacity}
    }
}
public struct _RotationEffect:ViewModifier {
    public var angle:Angle
    public var anchor:UnitPoint
    public init(angle:Angle,anchor:UnitPoint){self.angle=angle;self.anchor=anchor}
    public func body(content:Content)->some View {
        compositeBody(AnyView(content)) {
            $0.clockwise=angle.radians;$0.anchorX=anchor.x.native;$0.anchorY=anchor.y.native
        }
    }
}
public struct _ShadowEffect:ViewModifier {
    public var color:Color
    public var radius:CoreGraphics.CGFloat
    public var x:CoreGraphics.CGFloat
    public var y:CoreGraphics.CGFloat
    public init(color:Color,radius:CoreGraphics.CGFloat,x:CoreGraphics.CGFloat,y:CoreGraphics.CGFloat) {
        self.color=color;self.radius=radius;self.x=x;self.y=y
    }
    public func body(content:Content)->some View {
        compositeBody(AnyView(content)) {
            let rgba=color.channels
            $0.shadowR=rgba[0];$0.shadowG=rgba[1];$0.shadowB=rgba[2];$0.shadowAlpha=rgba[3]
            $0.shadowRadius=radius.native;$0.shadowX=x.native;$0.shadowY=y.native
        }
    }
}
public enum BlendMode:Sendable {
    case normal,multiply,screen,overlay,darken,lighten,colorDodge,colorBurn
    case softLight,hardLight,difference,exclusion,hue,saturation,color,luminosity
    case sourceAtop,destinationOver,destinationOut,plusDarker,plusLighter
    fileprivate var cgMode:Int32 {
        switch self {
        case .normal:0
        case .multiply:1
        case .screen:2
        case .overlay:3
        case .darken:4
        case .lighten:5
        case .colorDodge:6
        case .colorBurn:7
        case .hardLight:8
        case .softLight:9
        case .difference:10
        case .exclusion:11
        case .hue:12
        case .saturation:13
        case .color:14
        case .luminosity:15
        case .sourceAtop:20
        case .destinationOver:21
        case .destinationOut:23
        case .plusDarker:26
        case .plusLighter:27
        }
    }
}
public struct _BlendModeEffect:ViewModifier {
    public var blendMode:BlendMode
    public init(blendMode:BlendMode){self.blendMode=blendMode}
    public func body(content:Content)->some View {compositeBody(AnyView(content)) {$0.blend=blendMode.cgMode}}
}
public struct _CompositingGroupEffect:ViewModifier {
    public init(){}
    public func body(content:Content)->some View {compositeBody(AnyView(content)) {_ in}}
}
public extension View {
    func offset(_ offset:PackedAppKit.CGSize)->some View {modifier(_OffsetEffect(offset:offset))}
    func offset(x:CoreGraphics.CGFloat=0,y:CoreGraphics.CGFloat=0)->some View {
        offset(.init(width:x.native,height:y.native))
    }
    func opacity(_ opacity:Double)->some View {modifier(_OpacityEffect(opacity:opacity))}
    func rotationEffect(_ angle:Angle,anchor:UnitPoint = .center)->some View {
        modifier(_RotationEffect(angle:angle,anchor:anchor))
    }
    func shadow(color:Color=Color(red:0,green:0,blue:0,opacity:0.33),radius:CoreGraphics.CGFloat,
                x:CoreGraphics.CGFloat=0,y:CoreGraphics.CGFloat=0)->some View {
        modifier(_ShadowEffect(color:color,radius:radius,x:x,y:y))
    }
    func blendMode(_ mode:BlendMode)->some View {modifier(_BlendModeEffect(blendMode:mode))}
    func compositingGroup()->some View {modifier(_CompositingGroupEffect())}
}
