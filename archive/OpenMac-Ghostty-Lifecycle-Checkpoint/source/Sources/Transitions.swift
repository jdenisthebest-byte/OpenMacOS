public import CoreGraphics
import PackedAppKit

@frozen public struct UnitPoint: Equatable,Sendable {
    public var x:CoreGraphics.CGFloat
    public var y:CoreGraphics.CGFloat
    public init(x:CoreGraphics.CGFloat,y:CoreGraphics.CGFloat) {self.x=x;self.y=y}
    public static let center = Self(x:0.5,y:0.5)
    public static let topLeading = Self(x:0,y:0)
    public static let bottomTrailing = Self(x:1,y:1)
}

public struct AnyTransition: Sendable {
    fileprivate enum Operation:Sendable {
        case offset(Edge)
        case opacity
        case scale(Double,UnitPoint)
    }
    fileprivate let effects:[Operation]
    fileprivate let duration:Double?
    public static var identity:Self {.init(effects:[],duration:nil)}
    public static var opacity:Self {.init(effects:[.opacity],duration:nil)}
    public static func move(edge:Edge)->Self {.init(effects:[.offset(edge)],duration:nil)}
    public static func scale(scale:CoreGraphics.CGFloat,anchor:UnitPoint = .center)->Self {
        .init(effects:[.scale(scale.native,anchor)],duration:nil)
    }
    public func combined(with other:Self)->Self {
        .init(effects:effects+other.effects,duration:other.duration ?? duration)
    }
    public func animation(_ animation:Animation?)->Self {
        .init(effects:effects,duration:animation?.duration ?? 0)
    }
    fileprivate func placement(_ progress:Double)->TransitionPlacement {
        let p=max(0,min(1,progress))
        var out=TransitionPlacement()
        for effect in effects {
            switch effect {
            case .opacity: out.opacity *= p
            case .offset(let edge):
                switch edge {
                case .leading:out.dx -= 1-p
                case .trailing:out.dx += 1-p
                case .top:out.dy += 1-p
                case .bottom:out.dy -= 1-p
                }
            case .scale(let amount,let anchor):
                out.scale *= amount + (1-amount)*p
                out.anchor=anchor
            }
        }
        return out
    }
}
public struct TransitionTraitKey {
    public static var defaultValue:AnyTransition {.identity}
}
fileprivate struct TransitionPlacement {
    var dx=0.0,dy=0.0,scale=1.0,opacity=1.0
    var anchor:UnitPoint = .center
}
public extension View {
    func transition(_ value:AnyTransition)->some View {
        TransitionHost(view:AnyView(self),effect:value)
    }
}
@MainActor fileprivate struct TransitionHost:NSViewRepresentable {
    let view:AnyView
    let effect:AnyTransition
    @MainActor final class Coordinator {
        weak var container:NSView?
        var hosted:NSHostingView<AnyView>?
        var current:AnyTransition = .identity
        var clock:TimelineTimer?
        var began:Double?
        lazy var tickBox:TimelineTickBox = {
            let box=TimelineTickBox()
            box.tick={[weak self] in self?.step()}
            return box
        }()
        func place(_ t:Double) {
            guard let container else {return}
            let pos=current.placement(t)
            pd_sui_transition_apply(container,pos.dx,pos.dy,pos.scale,pos.anchor.x.native,pos.anchor.y.native,pos.opacity)
        }
        func arm() {
            clock?.cancel()
            clock=TimelineTimer(after:1.0/60,box:tickBox)
        }
        func step() {
            clock?.cancel();clock=nil
            guard let container else {return}
            guard pd_sui_view_has_visible_window(container)==1 else {arm();return}
            let now=pd_sui_native_clock()
            if began==nil {began=now}
            let duration=current.duration ?? 0.24
            let p=duration>0 ? min(1,max(0,(now-(began ?? now))/duration)) : 1
            place(p*p*(3-2*p))
            if p<1 {arm()}
        }
        func mount(_ node:AnyView,_ effect:AnyTransition,into host:NSView) {
            if let child=hosted {
                child.rootView=node
                return
            }
            current=effect;container=host
            let child=NSHostingView(rootView:node)
            hosted=child
            pd_sui_transition_content(host,child)
            guard !effect.effects.isEmpty, (effect.duration ?? 0.24)>0 else {place(1);return}
            place(0);arm()
        }
    }
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeNSView(context:Context)->NSView {pd_sui_transition_create()}
    func updateNSView(_ host:NSView,context:Context) {context.coordinator.mount(view,effect,into:host)}
    static func dismantleNSView(_ host:NSView,coordinator:Coordinator) {
        coordinator.clock?.cancel();coordinator.clock=nil
        pd_sui_transition_content(host,nil);coordinator.hosted=nil
    }
}
