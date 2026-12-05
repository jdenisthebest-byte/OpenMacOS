public struct Animation: Equatable, Sendable {
    public enum Timing: Sendable { case linear, easeIn, easeOut, easeInOut }

    public let duration: Double
    public let timing: Timing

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
