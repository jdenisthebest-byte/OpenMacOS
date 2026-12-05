import CSwiftUIBackend

public struct Animation: Equatable, Sendable {
    public enum Timing: Sendable { case linear, easeIn, easeOut, easeInOut }

    public let duration: Double
    public let timing: Timing
    private var springResponse:Double?=nil
    private var springDamping:Double=1
    private var repeatMode:Int=0
    public static func spring(response:Double=0.55,dampingFraction:Double=0.825,blendDuration:Double=0)->Self {
        let r=response.isFinite ? max(0.01,min(5,response)) : 0.55
        let d=dampingFraction.isFinite ? max(0.05,min(3,dampingFraction)) : 0.825
        let blend=blendDuration.isFinite ? max(0,min(2,blendDuration)) : 0
        return .init(duration:min(8,max(r,(4.6*r)/(6.283185307179586*d))+blend),timing:.linear,
                     springResponse:r,springDamping:d,repeatMode:0)
    }
    public func repeatForever(autoreverses:Bool=true)->Self {
        var copy=self; copy.repeatMode=autoreverses ? 2 : 1
        return copy
    }
    func sample(_ elapsed:Double)->(Double,Bool) {
        guard duration>0,duration.isFinite,elapsed.isFinite else {return (1,true)}
        let n=max(0,elapsed/duration)
        if repeatMode==0 && n>=1 {return (1,true)}
        let fraction=n-n.rounded(.down)
        let phase=repeatMode==2 && n.truncatingRemainder(dividingBy:2)>=1 ? 1-fraction : fraction
        if let response=springResponse {
            let x=pdui_damped_step(phase*duration,response,springDamping)
            return (max(-1,min(2,x)),false)
        }
        switch timing {
        case .linear:return (phase,false)
        case .easeIn:return (phase*phase,false)
        case .easeOut:return (1-(1-phase)*(1-phase),false)
        case .easeInOut:return (phase*phase*(3-2*phase),false)
        }
    }

    public static func linear(duration: Double = 0.35) -> Self { .init(duration: duration, timing: .linear) }
    public static func easeIn(duration: Double = 0.35) -> Self { .init(duration: duration, timing: .easeIn) }
    public static func easeOut(duration: Double = 0.35) -> Self { .init(duration: duration, timing: .easeOut) }
    public static func easeInOut(duration: Double = 0.35) -> Self { .init(duration: duration, timing: .easeInOut) }
    public static var `default`: Self { .easeInOut() }
}

public protocol TransactionKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public struct Transaction {
    public var animation: Animation?
    public var disablesAnimations = false
    private var values: [ObjectIdentifier: Any] = [:]

    public init() {}
    public init(animation: Animation?) { self.animation = animation }

    public subscript<K: TransactionKey>(_ key: K.Type) -> K.Value {
        get { values[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { values[ObjectIdentifier(key)] = newValue }
    }
}

@MainActor enum RenderAnimation {
    enum Selection {case inherited,disabled,animated(Animation)}
    static var current:Selection = .inherited
}

@MainActor @discardableResult public func withAnimation<Result>(
    _ animation:Animation? = .default,
    _ body:() throws->Result
) rethrows->Result {
    let old=RenderAnimation.current
    RenderAnimation.current=animation.map(RenderAnimation.Selection.animated) ?? .disabled
    defer {RenderAnimation.current=old}
    return try body()
}
