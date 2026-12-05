public import CoreGraphics
import PackedAppKit

public struct Gradient:Hashable,Sendable {
    public struct Stop:Hashable,Sendable {
        public var color:Color
        public var location:CoreGraphics.CGFloat
        public init(color:Color,location:CoreGraphics.CGFloat) {self.color=color;self.location=location}
    }
    public var stops:[Stop]
    public init(stops:[Stop]) {self.stops=stops}
    public init(colors:[Color]) {
        self.stops=colors.enumerated().map{.init(color:$0.element,location:.init(Double($0.offset)/Double(max(1,colors.count-1))))}
    }
    fileprivate var native:[PDSUIGradientStop] {
        stops.prefix(64).filter {$0.location.native.isFinite}
          .sorted{$0.location.native<$1.location.native}
          .map{stop in let c=stop.color.channels
              return .init(location:stop.location.native,r:c[0],g:c[1],b:c[2],a:c[3])
          }
    }
}

public struct LinearGradient:View {
    public var gradient:Gradient
    public var startPoint:UnitPoint
    public var endPoint:UnitPoint
    public init(gradient:Gradient,startPoint:UnitPoint,endPoint:UnitPoint) {
        self.gradient=gradient;self.startPoint=startPoint;self.endPoint=endPoint
    }
    public var body:some View {GradientView(gradient:gradient,style:.init(kind:0,x0:startPoint.x.native,
        y0:startPoint.y.native,x1:endPoint.x.native,y1:endPoint.y.native,r0:0,r1:0,angle:0))}
}
public struct RadialGradient:View {
    public var gradient:Gradient
    public var center:UnitPoint
    public var startRadius:CoreGraphics.CGFloat
    public var endRadius:CoreGraphics.CGFloat
    public init(gradient:Gradient,center:UnitPoint,startRadius:CoreGraphics.CGFloat,endRadius:CoreGraphics.CGFloat) {
        self.gradient=gradient;self.center=center;self.startRadius=startRadius;self.endRadius=endRadius
    }
    public var body:some View {GradientView(gradient:gradient,style:.init(kind:1,x0:center.x.native,y0:center.y.native,
        x1:0,y1:0,r0:startRadius.native,r1:endRadius.native,angle:0))}
}
public struct AngularGradient:View {
    public var gradient:Gradient
    public var center:UnitPoint
    public var angle:Angle
    public init(gradient:Gradient,center:UnitPoint,angle:Angle = .zero) {
        self.gradient=gradient;self.center=center;self.angle=angle
    }
    public var body:some View {GradientView(gradient:gradient,style:.init(kind:2,x0:center.x.native,y0:center.y.native,
        x1:0,y1:0,r0:0,r1:0,angle:angle.radians))}
}
@MainActor private struct GradientView:NSViewRepresentable {
    let gradient:Gradient
    let style:PDSUIGradientStyle
    func makeNSView(context:Context)->NSView {pd_sui_gradient_view()}
    func updateNSView(_ view:NSView,context:Context) {
        gradient.native.withUnsafeBufferPointer {pd_sui_gradient_configure(view,style,$0.baseAddress,$0.count)}
    }
}
