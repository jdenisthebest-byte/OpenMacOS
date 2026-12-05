// SPDX-License-Identifier: MIT
// Implemented from public API descriptions and observed symbol signatures.
// An experimental subset, not a claim of Apple's protocol witness layout.

public import Foundation
public import UniformTypeIdentifiers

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

/// The local test context only describes the initiating in-process event.
public struct IntentParameterContext<Value: _IntentValue>: Sendable {
    public let userActivated: Bool
    public init(userActivated: Bool) { self.userActivated = userActivated }
}

public protocol Resolver: Hashable, Sendable {
    associatedtype Input: _IntentValue
    associatedtype Output: _IntentValue
    func resolve(from input: Input, context: IntentParameterContext<Output>) async throws -> Output?
}

public protocol ResolverSpecification<Output>: Hashable, Sendable, Sequence where Element == any Resolver {
    associatedtype Output: _IntentValue
}

public extension ResolverSpecification {
    typealias Value = Output
    /// Return a typed value already provided by the caller without coercing it.
    func resolve(_ value: Output) -> Output { value }
}

public struct EmptyResolverSpecification<V: _IntentValue>: ResolverSpecification {
    public typealias Output = V
    public init() {}
    public func makeIterator() -> IndexingIterator<[any Resolver]> { [any Resolver]().makeIterator() }
}

public protocol _IntentValue {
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
public protocol IntentResult {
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

extension IntentResultContainer: Sendable where Value: Sendable {}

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

/// Logical execution targets. This standalone implementation never starts an extension.
public struct IntentExecutionTargets: OptionSet, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static var main: Self { Self(rawValue: 1) }
    public static var appIntentsExtension: Self { Self(rawValue: 2) }
    public static var widgetKitExtension: Self { Self(rawValue: 4) }
    public static var `default`: Self { .main }
}

public enum InputConnectionBehavior: Sendable {
    case `default`, never, connectToPreviousIntentResult

    public func acceptsPreviousResult(automaticConnection: Bool) -> Bool {
        switch self {
        case .default: return automaticConnection
        case .never: return false
        case .connectToPreviousIntentResult: return true
        }
    }
}

public protocol PersistentlyIdentifiable {
    static var persistentIdentifier: String { get }
}

public extension PersistentlyIdentifiable {
    static var persistentIdentifier: String { String(reflecting: Self.self) }
}

public protocol EntityIdentifierConvertible {
    static func entityIdentifier(for serialized: String) -> Self?
    var entityIdentifierString: String { get }
}
extension String: EntityIdentifierConvertible {
    public static func entityIdentifier(for serialized: String) -> String? { serialized }
    public var entityIdentifierString: String { self }
}
extension Int: EntityIdentifierConvertible {
    public static func entityIdentifier(for serialized: String) -> Int? { Int(serialized) }
    public var entityIdentifierString: String { String(self) }
}

/// Text and optional encoded image data for local display.
public struct DisplayRepresentation: ExpressibleByStringLiteral, Sendable {
    public struct Image: Sendable {
        public let encodedBytes: [UInt8]
        public let isTemplate: Bool?
        public init(encodedBytes: [UInt8], isTemplate: Bool? = nil) {
            self.encodedBytes = encodedBytes
            self.isTemplate = isTemplate
        }
        public init(data:Data,isTemplate:Bool?=nil) { self.init(encodedBytes:Array(data),isTemplate:isTemplate) }
    }
    public var title: String { get { localizedTitle.resolved() } set { localizedTitle = .init(stringLiteral:newValue) } }
    public var subtitle: String? { get { localizedSubtitle?.resolved() } set { localizedSubtitle = newValue.map(LocalizedStringResource.init(stringLiteral:)) } }
    public var localizedTitle: LocalizedStringResource
    public var localizedSubtitle: LocalizedStringResource?
    public var image: Image?
    public init(title: String, subtitle: String? = nil, image: Image? = nil) {
        self.init(title:LocalizedStringResource(stringLiteral:title),subtitle:subtitle.map { .init(stringLiteral:$0) },image:image)
    }
    public init(title:LocalizedStringResource,subtitle:LocalizedStringResource?=nil,image:Image?=nil) {
        self.localizedTitle = title; self.localizedSubtitle = subtitle; self.image = image
    }
    public init(stringLiteral: String) { self.init(title: stringLiteral) }
}

public struct TypeDisplayRepresentation: Sendable {
    public let name: String
    public let numericFormat: String?
    public init(name: String, numericFormat: String? = nil) {
        self.name = name
        self.numericFormat = numericFormat
    }
    public init(name:LocalizedStringResource,numericFormat:LocalizedStringResource?=nil) {
        self.init(name:name.resolved(),numericFormat:numericFormat?.resolved())
    }
}

public struct IntentDescription: Sendable {
    public let text: String
    public init(_ text: String) { self.text = text }
}

public protocol TypeDisplayRepresentable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { get }
}
public protocol InstanceDisplayRepresentable: CustomLocalizedStringResourceConvertible {
    var displayRepresentation: DisplayRepresentation { get }
}
public protocol DisplayRepresentable: TypeDisplayRepresentable, InstanceDisplayRepresentable {}
public protocol CaseDisplayRepresentable: CaseIterable, Hashable, CustomLocalizedStringResourceConvertible {
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] { get }
}
public extension InstanceDisplayRepresentable {
    var localizedStringResource:LocalizedStringResource { displayRepresentation.localizedTitle }
}
public extension CaseDisplayRepresentable {
    var localizedStringResource:LocalizedStringResource {
        Self.caseDisplayRepresentations[self]?.localizedTitle ?? .init(stringLiteral:String(describing:self))
    }
}
extension UUID: EntityIdentifierConvertible {
    public static func entityIdentifier(for serialized:String)->UUID? { UUID(uuidString:serialized) }
    public var entityIdentifierString:String { uuidString }
}
public protocol StaticDisplayRepresentable: CaseDisplayRepresentable, TypeDisplayRepresentable {}
public protocol AppValue: _IntentValue, Sendable, PersistentlyIdentifiable, TypeDisplayRepresentable {}
public protocol AppEnum: AppValue, StaticDisplayRepresentable, RawRepresentable
    where RawValue: LosslessStringConvertible {}

public struct LocalRawEnumResolver<Value: AppEnum>: Resolver {
    public init() {}
    public func resolve(from input: String, context: IntentParameterContext<Value>) async throws -> Value? {
        guard context.userActivated, let raw = Value.RawValue(input) else { return nil }
        return Value(rawValue: raw)
    }
}

public struct LocalEnumResolverSpecification<Value: AppEnum>: ResolverSpecification {
    public typealias Output = Value
    public init() {}
    public func makeIterator() -> IndexingIterator<[any Resolver]> {
        let resolvers: [any Resolver] = [LocalRawEnumResolver<Value>()]
        return resolvers.makeIterator()
    }
}

public extension AppEnum {
    var caseDisplayRepresentation: DisplayRepresentation? { Self.caseDisplayRepresentations[self] }
    static var defaultResolverSpecification: some ResolverSpecification<Self> {
        LocalEnumResolverSpecification<Self>()
    }
}

/// Local collection of results. The guest lacks Foundation's localized prompt API.
public protocol ResultsCollection<Result> {
    associatedtype Result: _IntentValue
    var items: [Result.ValueType] { get }
    var usesIndexedCollation: Bool { get }
    static var empty: Self { get }
}
extension Array: ResultsCollection where Element: _IntentValue {
    public typealias Result = Element
    public var items: [Element.ValueType] { compactMap { $0 as? Element.ValueType } }
    public var usesIndexedCollation: Bool { false }
    public static var empty: Self { [] }
}

/// Marks an API whose consumer may supply its own in-process dependencies.
public protocol _SupportsAppDependencies {}

public protocol DynamicOptionsProvider: _SupportsAppDependencies {
    associatedtype Result: ResultsCollection
    associatedtype DefaultValue: _IntentValue = Result.Result
    func results() async throws -> Result
    func defaultResult() async -> DefaultValue?
}
public extension DynamicOptionsProvider {
    func defaultResult() async -> DefaultValue? { nil }
}

public protocol AppEntity: AppValue, DisplayRepresentable, Identifiable
    where ID: EntityIdentifierConvertible {
    associatedtype DefaultQuery: EntityQuery where DefaultQuery.Entity == Self
    static var defaultQuery: DefaultQuery { get }
}
public extension AppEntity {
    static var defaultResolverSpecification: EmptyResolverSpecification<Self> { EmptyResolverSpecification() }
}

public protocol EntityQuery: DynamicOptionsProvider, PersistentlyIdentifiable {
    associatedtype Entity: AppEntity
    init()
    func entities(for identifiers: [Entity.ID]) async throws -> [Entity]
    func suggestedEntities() async throws -> Result
    func displayRepresentations(for identifiers: [Entity.ID]) async throws -> [Entity.ID: DisplayRepresentation]
    static var allowedExecutionTargets: IntentExecutionTargets { get }
}
public extension EntityQuery {
    func results() async throws -> Result { try await suggestedEntities() }
    func displayRepresentations(for identifiers: [Entity.ID]) async throws -> [Entity.ID: DisplayRepresentation] {
        var result: [Entity.ID: DisplayRepresentation] = [:]
        for entity in try await entities(for: identifiers) {
            result[entity.id] = entity.displayRepresentation
        }
        return result
    }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
}

public protocol EntityStringQuery: EntityQuery {
    func entities(matching string: String) async throws -> Result
}
public protocol EnumerableEntityQuery: EntityQuery {
    func allEntities() async throws -> Result
    static var findIntentDescription: IntentDescription? { get }
}
public extension EnumerableEntityQuery {
    static var findIntentDescription: IntentDescription? { nil }
}

private protocol PDIntentOptional { static var unassignedOptionalValue:Any {get} }
extension Optional: PDIntentOptional { static var unassignedOptionalValue:Any { Self.none as Any } }

@propertyWrapper public final class EntityProperty<Value: _IntentValue> {
    private var assigned: Value?
    public let localizedTitle: LocalizedStringResource?
    public var resolvedValue: Value? { assigned }
    public var wrappedValue: Value {
        get {
            if let value=assigned {return value}
            if let type=Value.self as? any PDIntentOptional.Type,
               let empty=type.unassignedOptionalValue as? Value {return empty}
            preconditionFailure("Required entity field has not been assigned")
        }
        set {assigned=newValue}
    }
    public init(wrappedValue:Value) { assigned=wrappedValue;localizedTitle=nil }
    private init(localizedTitle:LocalizedStringResource) {self.localizedTitle=localizedTitle}
}
public extension EntityProperty where Value.ValueType == String {
    convenience init(title:LocalizedStringResource) {self.init(localizedTitle:title)}
}
public extension EntityProperty where Value.ValueType == Int {
    convenience init(title:LocalizedStringResource) {self.init(localizedTitle:title)}
}
public extension EntityProperty where Value.ValueType: AppEnum {
    convenience init(title:LocalizedStringResource) {self.init(localizedTitle:title)}
}

/// A typed local parameter model. UI hints are retained, not interpreted as an
/// Apple Shortcuts UI or authorization to access a file.
@propertyWrapper public final class IntentParameter<Value: _IntentValue & Sendable> {
    public enum DoubleControlStyle: Hashable, Sendable { case field, slider, stepper }
    public typealias InclusiveRange<T> = (lowerBound: T, upperBound: T)
    public let title: LocalizedStringResource?
    public let description: LocalizedStringResource?
    public let requestValueDialog: IntentDialog?
    public let requestDisambiguationDialog: IntentDialog?
    public let inputConnectionBehavior: InputConnectionBehavior
    public private(set) var controlStyle: DoubleControlStyle?
    public private(set) var inclusiveRange: InclusiveRange<Double>?
    public private(set) var supportedValues: [Value.ValueType]?
    public private(set) var supportedContentTypes: [UTType]?
    public private(set) var inputOptions: String.IntentInputOptions?
    public private(set) var displayName: Bool.IntentDisplayName?
    private var options: (() async throws -> [Value.ValueType])?
    private var assigned: Value?
    public var resolvedValue: Value? { assigned }
    public var wrappedValue: Value {
        get {
            if let value = assigned { return value }
            if let type = Value.self as? any PDIntentOptional.Type,
               let empty = type.unassignedOptionalValue as? Value { return empty }
            preconditionFailure("Required App Intents parameter has not been assigned")
        }
        set { assigned = newValue }
    }
    public var projectedValue: IntentParameter<Value> { self }
    public init(wrappedValue: Value) {
        self.assigned = wrappedValue
        self.title = nil
        self.description = nil
        self.requestValueDialog = nil
        self.requestDisambiguationDialog = nil
        self.inputConnectionBehavior = .default
    }
    public enum ParameterError: Error { case incompatibleOptions }
    public func configuredOptions() async throws -> [Value.ValueType]? {
        if let options { return try await options() }
        return supportedValues
    }
    private init(localTitle: LocalizedStringResource, description: LocalizedStringResource?,
                 defaultValue: Value.UnwrappedType?, requestValueDialog: IntentDialog?,
                 requestDisambiguationDialog: IntentDialog? = nil,
                 inputConnectionBehavior: InputConnectionBehavior) {
        self.title = localTitle
        self.description = description
        self.requestValueDialog = requestValueDialog
        self.requestDisambiguationDialog = requestDisambiguationDialog
        self.inputConnectionBehavior = inputConnectionBehavior
        if let defaultValue { self.assigned = defaultValue as? Value }
    }
}

public extension IntentParameter where Value.ValueType: AppEnum {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: _const Value.UnwrappedType? = nil, requestValueDialog: IntentDialog? = nil,
                     requestDisambiguationDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default,
                     supportedValues: [Value.ValueType]) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, requestDisambiguationDialog: requestDisambiguationDialog,
                  inputConnectionBehavior: inputConnectionBehavior)
        self.supportedValues = supportedValues
    }
}
public extension IntentParameter where Value.ValueType: AppEntity {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: Value.UnwrappedType? = nil, requestValueDialog: IntentDialog? = nil,
                     requestDisambiguationDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, requestDisambiguationDialog: requestDisambiguationDialog,
                  inputConnectionBehavior: inputConnectionBehavior)
    }
    @_disfavoredOverload
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: _const Value.UnwrappedType? = nil, requestValueDialog: IntentDialog? = nil,
                     requestDisambiguationDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, requestDisambiguationDialog: requestDisambiguationDialog,
                  inputConnectionBehavior: inputConnectionBehavior)
    }
    convenience init<OptionsProvider: DynamicOptionsProvider>(
                     title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     requestValueDialog: IntentDialog? = nil, requestDisambiguationDialog: IntentDialog? = nil,
                     inputConnectionBehavior: _const InputConnectionBehavior = .default, optionsProvider: OptionsProvider)
                     where OptionsProvider.DefaultValue.ValueType == Value.ValueType {
        self.init(localTitle: title, description: description, defaultValue: nil,
                  requestValueDialog: requestValueDialog, requestDisambiguationDialog: requestDisambiguationDialog,
                  inputConnectionBehavior: inputConnectionBehavior)
        self.options = {
            let result = try await optionsProvider.results()
            return try result.items.map {
                guard let option = $0 as? Value.ValueType else { throw ParameterError.incompatibleOptions }
                return option
            }
        }
    }
}
public extension IntentParameter where Value.ValueType == IntentFile {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: Value.UnwrappedType? = nil, supportedContentTypes: [UTType],
                     requestValueDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, inputConnectionBehavior: inputConnectionBehavior)
        self.supportedContentTypes = supportedContentTypes
    }
}
public extension IntentParameter where Value.ValueType == String {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: _const Value.UnwrappedType? = nil, inputOptions: String.IntentInputOptions? = nil,
                     requestValueDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, inputConnectionBehavior: inputConnectionBehavior)
        self.inputOptions = inputOptions
    }
}
public extension IntentParameter where Value.ValueType == Bool {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: _const Value.UnwrappedType? = nil, displayName: Bool.IntentDisplayName? = nil,
                     requestValueDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, inputConnectionBehavior: inputConnectionBehavior)
        self.displayName = displayName
    }
}
public extension IntentParameter where Value.ValueType == Double {
    convenience init(title: LocalizedStringResource, description: LocalizedStringResource? = nil,
                     default: _const Value.UnwrappedType? = nil, controlStyle: _const DoubleControlStyle = .stepper,
                     inclusiveRange: _const InclusiveRange<Double>? = nil,
                     requestValueDialog: IntentDialog? = nil, inputConnectionBehavior: _const InputConnectionBehavior = .default) {
        self.init(localTitle: title, description: description, defaultValue: `default`,
                  requestValueDialog: requestValueDialog, inputConnectionBehavior: inputConnectionBehavior)
        self.controlStyle = controlStyle
        self.inclusiveRange = inclusiveRange
    }
    /// A local caller checks input before assigning or executing a parameter.
    func accepts(_ candidate: Double) -> Bool {
        guard candidate.isFinite else { return false }
        guard let range = inclusiveRange else { return true }
        return candidate >= range.lowerBound && candidate <= range.upperBound
    }
}

public extension String {
    struct IntentInputOptions: Sendable {
        public enum KeyboardType: Sendable { case `default`, asciiCapable, numbersAndPunctuation, numberPad, emailAddress }
        public enum CapitalizationType: Sendable { case none, words, sentences, allCharacters }
        public var keyboardType: KeyboardType
        public var capitalizationType: CapitalizationType
        public var multiline: Bool
        public var autocorrect: Bool
        public var smartQuotes: Bool
        public var smartDashes: Bool
        public init(keyboardType: _const KeyboardType, capitalizationType: _const CapitalizationType,
                    multiline: _const Bool, autocorrect: _const Bool, smartQuotes: _const Bool, smartDashes: _const Bool) {
            self.keyboardType = keyboardType
            self.capitalizationType = capitalizationType
            self.multiline = multiline
            self.autocorrect = autocorrect
            self.smartQuotes = smartQuotes
            self.smartDashes = smartDashes
        }
    }
}

public extension Bool {
    struct IntentDisplayName: Sendable {
        public var trueName: String
        public var falseName: String
        public init(trueName: String, falseName: String) { self.trueName = trueName; self.falseName = falseName }
        public func name(for value: Bool) -> String { value ? trueName : falseName }
    }
}

@dynamicMemberLookup public final class IntentProjection<Root> {
    private let root: Root
    public init(_ root: Root) { self.root = root }
    public func resolved<T: _IntentValue>(at path: KeyPath<Root,T>) -> T.UnwrappedType? {
        root[keyPath: path] as? T.UnwrappedType
    }
    public subscript<T: _IntentValue>(dynamicMember path: KeyPath<Root,T>) -> T.UnwrappedType {
        guard let value = resolved(at: path) else { preconditionFailure("Unresolved AppIntents parameter") }
        return value
    }
}

@propertyWrapper public final class IntentParameterDependency<Root> {
    private let path: PartialKeyPath<Root>
    public private(set) var wrappedValue: IntentProjection<Root>?
    public init<T: _IntentValue, P: IntentParameter<T>>(_ path: KeyPath<Root,P>) { self.path = path }
    public func bind(_ root: Root) { _ = root[keyPath: path]; wrappedValue = IntentProjection(root) }
    public func unbind() { wrappedValue = nil }
}

public protocol ParameterSummary {}
public struct ParameterSummaryString<Root>: ExpressibleByStringInterpolation {
    public struct StringInterpolation: StringInterpolationProtocol {
        fileprivate var renderers: [(Root) -> String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {
            renderers.reserveCapacity(interpolationCount >= 0 && interpolationCount < 4096 ? interpolationCount * 2 + 1 : 0)
        }
        public mutating func appendLiteral(_ value: String) { renderers.append { _ in value } }
        public mutating func appendInterpolation<T: _IntentValue, P: KeyPath<Root,IntentParameter<T>>>(_ path: P) {
            renderers.append { String(describing: $0[keyPath: path].wrappedValue) }
        }
    }
    fileprivate let renderers: [(Root) -> String]
    public init(stringLiteral: String) { renderers = [{ _ in stringLiteral }] }
    public init(stringInterpolation: StringInterpolation) { renderers = stringInterpolation.renderers }
}
public struct IntentParameterSummary<Root>: ParameterSummary {
    private let value: ParameterSummaryString<Root>
    public let table: String?
    public init(_ value: ParameterSummaryString<Root>, table: String? = nil) { self.value = value; self.table = table }
    public func render(for root: Root) -> String { value.renderers.map { $0(root) }.joined() }
}

public struct IntentDialog: ExpressibleByStringLiteral, Sendable {
    public let text: String
    public init(_ text: String) { self.text = text }
    public init(stringLiteral: String) { self.init(stringLiteral) }
}

/// In-process data with an optional caller-supplied URL, never a sandbox grant.
public struct IntentFile: _IntentValue, Sendable {
    public let filename: String
    public let bytes: [UInt8]
    public let fileURL:URL?
    public init(filename:String,bytes:[UInt8]) { self.filename=filename;self.bytes=bytes;self.fileURL=nil }
    public init(fileURL:URL,filename:String,bytes:[UInt8]) { self.fileURL=fileURL;self.filename=filename;self.bytes=bytes }
}

public enum IntentAuthenticationPolicy: Sendable {
    case alwaysAllowed, requiresAuthentication, requiresLocalDeviceAuthentication
}

/// An independently implemented local intent contract with a Foundation title.
public protocol AppIntent: _SupportsAppDependencies, PersistentlyIdentifiable, Sendable {
    associatedtype PerformResult: IntentResult & Sendable
    associatedtype SummaryContent: ParameterSummary
    init()
    static var title: LocalizedStringResource { get }
    static var description: IntentDescription? { get }
    static var parameterSummary: SummaryContent { get }
    static var authenticationPolicy: IntentAuthenticationPolicy { get }
    static var openAppWhenRun: Bool { get }
    static var isDiscoverable: Bool { get }
    static var supportedModes: IntentModes { get }
    static var allowedExecutionTargets: IntentExecutionTargets { get }
    func perform() async throws -> PerformResult
}

public extension AppIntent {
    static var description: IntentDescription? { nil }
    static var openAppWhenRun: Bool { false }
    static var isDiscoverable: Bool { true }
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
    static var supportedModes: IntentModes { openAppWhenRun ? .foreground : [.foreground, .background] }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static var persistentIdentifier: String { String(reflecting: Self.self) }
    static var parameterSummary: some ParameterSummary {
        IntentParameterSummary<Self>(ParameterSummaryString(stringLiteral: Self.title.resolved()))
    }
}

public enum LocalIntentExecutionError: Error, Equatable, Sendable {
    case notUserActivated, unsupportedExecutionMode, unsupportedExecutionTarget, authenticationUnavailable
}

/// App-owned foreground dispatcher, not an Apple Shortcuts service. No
/// authenticated policy is treated as passed on a platform without that service.
public func performLocal<I: AppIntent>(_ intent: I, userActivated: Bool) async throws -> I.PerformResult {
    guard userActivated else { throw LocalIntentExecutionError.notUserActivated }
    guard I.allowedExecutionTargets.contains(.main) else { throw LocalIntentExecutionError.unsupportedExecutionTarget }
    guard I.supportedModes.contains(.foreground) else { throw LocalIntentExecutionError.unsupportedExecutionMode }
    guard I.authenticationPolicy == .alwaysAllowed else { throw LocalIntentExecutionError.authenticationUnavailable }
    return try await intent.perform()
}
