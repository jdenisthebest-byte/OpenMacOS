public import CoreGraphics
import PackedAppKit

public struct _TrimmedShape<S:Shape>:Shape {
    public var shape:S
    public var startFraction:CoreGraphics.CGFloat
    public var endFraction:CoreGraphics.CGFloat
    public init(shape:S,startFraction:CoreGraphics.CGFloat,endFraction:CoreGraphics.CGFloat) {
        self.shape=shape;self.startFraction=startFraction;self.endFraction=endFraction
    }
    public func path(in rect:CoreGraphics.CGRect)->Path {
        shape.path(in:rect).trimmedPath(from:startFraction,to:endFraction)
    }
}
public extension Shape {
    func trim(from startFraction:CoreGraphics.CGFloat=0,to endFraction:CoreGraphics.CGFloat=1)->_TrimmedShape<Self> {
        .init(shape:self,startFraction:startFraction,endFraction:endFraction)
    }
}
public extension Path {
    func trimmedPath(from start:CoreGraphics.CGFloat,to end:CoreGraphics.CGFloat)->Path {
        let from=start.native,to=end.native
        guard from.isFinite,to.isFinite,from<to,from<1,to>0 else {return Path()}
        if from<=0 && to>=1 {return self}
        typealias P=(x:Double,y:Double)
        var segments:[(P,P,Double,Bool)]=[]
        var point:P?,origin:P?
        var startsRun=true,total=0.0
        func segment(_ target:P) {
            defer {point=target}
            guard let point,target.x.isFinite,target.y.isFinite,point.x.isFinite,point.y.isFinite else {
                startsRun=true
                return
            }
            let dx=target.x-point.x,dy=target.y-point.y,length=(dx*dx+dy*dy).squareRoot()
            guard length.isFinite,length>0 else {return}
            total+=length
            segments.append((point,target,length,startsRun));startsRun=false
        }
        for p in pieces.prefix(32768) {
            switch p.kind {
            case 0:point=(p.x,p.y);origin=point;startsRun=true
            case 1:segment((p.x,p.y))
            case 2:
                guard let initial=point else {continue}
                for i in 1...16 {
                    let t=Double(i)/16,u=1-t
                    let a=u*u*u,b=3*u*u*t,c=3*u*t*t,d=t*t*t
                    segment((a*initial.x+b*p.cx1+c*p.cx2+d*p.x,a*initial.y+b*p.cy1+c*p.cy2+d*p.y))
                }
            case 3:if let origin {segment(origin)}
            default:break
            }
        }
        guard total>0,total.isFinite else {return Path()}
        var result=Path();result.strokeStyle=strokeStyle
        let lower=max(0,from)*total,upper=min(1,to)*total
        var cursor=0.0,opened=false
        for (a,b,n,newSubpath) in segments {
            let begin=max(cursor,lower),end=min(cursor+n,upper)
            if end>begin {
                let t=(begin-cursor)/n,u=(end-cursor)/n
                if newSubpath || !opened {result.add(0,a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t)}
                result.add(1,a.x+(b.x-a.x)*u,a.y+(b.y-a.y)*u);opened=true
            }
            cursor+=n
            if cursor>=upper {break}
        }
        return result
    }
}
