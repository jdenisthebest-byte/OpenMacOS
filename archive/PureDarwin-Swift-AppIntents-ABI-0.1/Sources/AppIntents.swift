// SPDX-License-Identifier: MIT
// Implemented from public API descriptions and observed symbol signatures.
// An experimental subset, not a claim of Apple's protocol witness layout.

/// In-process run-mode selection. No platform automation or background service.
public struct IntentModes: OptionSet, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static var background: IntentModes { IntentModes(rawValue: 1) }
    public static var foreground: IntentModes { IntentModes(rawValue: 2) }

    /// Choose whether the local caller can honor the requested run mode.
    public func allowsExecution(isForeground: Bool) -> Bool {
        isForeground ? contains(.foreground) : contains(.background)
    }
}

/// A local resolver backed by the value already provided by the caller.
public protocol ResolverSpecification: Sendable {
    associatedtype Value: _IntentValue
    func resolve(_ value: Value) -> Value
}

public struct EmptyResolverSpecification<V: _IntentValue>: ResolverSpecification {
    public init() {}
    public func resolve(_ value: V) -> V { value }
}

public protocol _IntentValue: Sendable {
    associatedtype ValueType: _IntentValue = Self
    associatedtype UnwrappedType: _IntentValue = Self
    associatedtype Specification: ResolverSpecification = EmptyResolverSpecification<Self>
    static var defaultResolverSpecification: Specification { get }
}

extension _IntentValue where Specification == EmptyResolverSpecification<Self> {
    public static var defaultResolverSpecification: Specification { EmptyResolverSpecification() }
}

extension String: _IntentValue {}
extension Bool: _IntentValue {}
extension Int: _IntentValue {}
extension Double: _IntentValue {}
extension Never: _IntentValue {}
extension Array: _IntentValue where Element: _IntentValue {}
extension Optional: _IntentValue where Wrapped: _IntentValue {
    public typealias ValueType = Wrapped.ValueType
    public typealias UnwrappedType = Wrapped.UnwrappedType
}

/// Typed result values returned to the initiating process.
public protocol IntentResult: Sendable {
    associatedtype Value: _IntentValue = Never
    associatedtype OpensAppIntent: Sendable = Never
    associatedtype Snippet: Sendable = Never
    associatedtype Dialog: Sendable = Never
    var value: Value? { get }
}

public protocol ReturnsValue<Value>: IntentResult {}

public struct IntentResultContainer<Value: _IntentValue, OpensAppIntent: Sendable, Snippet: Sendable, Dialog: Sendable>: IntentResult, ReturnsValue {
    public let value: Value?
    public let opensIntent: OpensAppIntent?
    public let snippet: Snippet?
    public let dialog: Dialog?
    public let activityIdentifier: String?
    fileprivate init(value: Value?, opensIntent: OpensAppIntent? = nil, snippet: Snippet? = nil,
                     dialog: Dialog? = nil, activityIdentifier: String? = nil) {
        self.value = value
        self.opensIntent = opensIntent
        self.snippet = snippet
        self.dialog = dialog
        self.activityIdentifier = activityIdentifier
    }
}

extension IntentResult {
    public static func result() -> Self
      where Self == IntentResultContainer<Never, Never, Never, Never> {
        Self(value: nil)
    }
    public static func result<V: _IntentValue>(value: V) -> Self
      where Self == IntentResultContainer<V, Never, Never, Never> {
        Self(value: value)
    }
}
