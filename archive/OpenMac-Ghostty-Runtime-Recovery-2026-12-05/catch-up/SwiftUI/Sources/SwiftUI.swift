// Clean-room SwiftUI subset for rebuilt PureDarwin apps. Rendering is main-actor only.
import CSwiftUIBackend
import Foundation
import Combine
import PackedAppKit

@MainActor public protocol View {
    static func _makeView(view:_GraphValue<Self>,inputs:_ViewInputs)->_ViewOutputs
    static func _makeViewList(view:_GraphValue<Self>,inputs:_ViewListInputs)->_ViewListOutputs
    static func _viewListCount(inputs:_ViewListCountInputs)->Int?
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
}

@MainActor @resultBuilder public enum ViewBuilder {
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ content: C) -> C { content }
    public static func buildBlock<each C: View>(_ content: repeat each C) -> TupleView<(repeat each C)> {
        TupleView((repeat each content))
    }
    public static func buildEither<T: View, F: View>(first: T) -> _ConditionalContent<T,F> {
        _ConditionalContent(storage: .trueContent(first))
    }
    public static func buildEither<T: View, F: View>(second: F) -> _ConditionalContent<T,F> {
        _ConditionalContent(storage: .falseContent(second))
    }
    public static func buildIf<C: View>(_ content: C?) -> C? { content }
    public static func buildLimitedAvailability<C: View>(_ content: C) -> AnyView { AnyView(content) }
}

@MainActor private indirect enum Node {
    case empty
    case group([Node])
    case stack(Bool, Double, Int32, Node)
    case hidden(Node)
    case safeArea(SafeAreaRegions,Edge.Set,Node)
    case idealSize(Bool,Bool,Node)
    case aspect(Double?,ContentMode,Node)
    case frontOverlay(Alignment,Node,Node)
    case background(Alignment,Node,Node)
    case scrollID(AnyHashable,Node)
    case position(Double,Double,Node)
    case zIndex(Double,Node)
    case shortcut(KeyboardShortcut?,Node)
    case inset(Double, Node)
    case edges(EdgeInsets,Node)
    case geometry((Double,Double)->Node)
    case sized(FrameConstraint,Node)
    case layers(Alignment,Node)
    case spacer(Double)
    case label(String,[NativeTextStyle],TextAlignment,Text.TruncationMode,Int?,Bool)
    case platform(AppKitViewPlan)
    case button(AnyView, ButtonPresentation, () -> Void,Color?)
    case field(String,Binding<String>,FocusedValues,NativeFocusRequest?,FieldEvents)
}

@MainActor private protocol Primitive { func node(_ budget: Int) -> Node }
@MainActor private enum TraitRenderValues {static var values:[ObjectIdentifier:Any]=[:]}
@MainActor struct TagTraitScope<Content:View>:View,Primitive {
    let content:Content
    let key:ObjectIdentifier
    let value:Any
    var body:Never {preconditionFailure("Trait values are consumed during layout")}
    fileprivate func node(_ budget:Int)->Node {
        let old=TraitRenderValues.values[key]
        TraitRenderValues.values[key]=value
        defer {TraitRenderValues.values[key]=old}
        return resolve(content,budget)
    }
}
@MainActor struct AspectScope<Content:View>:View,Primitive {
    let content:Content
    let ratio:Double?
    let mode:ContentMode
    var body:Never {preconditionFailure("Aspect ratio is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.aspect(ratio,mode,resolve(content,budget))}
}

@MainActor struct FixedSizeScope<Content:View>:View,Primitive {
    let content:Content
    let horizontal:Bool
    let vertical:Bool
    var body:Never {preconditionFailure("Fixed size is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.idealSize(horizontal,vertical,resolve(content,budget))}
}
@MainActor struct BackgroundScope<Base:View,Back:View>:View,Primitive {
    let base:Base
    let background:Back
    let alignment:Alignment
    var body:Never {preconditionFailure("Background is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.background(alignment,resolve(base,budget),resolve(background,budget))}
}
@MainActor struct FrontOverlayScope<Base:View,Overlay:View>:View,Primitive {
    let base:Base
    let overlay:Overlay
    let alignment:Alignment
    var body:Never {preconditionFailure("Overlay is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.frontOverlay(alignment,resolve(base,budget),resolve(overlay,budget))}
}
@MainActor struct SafeAreaScope<Content:View>:View,Primitive {
    let content:Content
    let regions:SafeAreaRegions
    let edges:Edge.Set
    var body:Never {preconditionFailure("Safe area is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.safeArea(regions,edges,resolve(content,budget))}
}
@MainActor struct ScrollReaderScope<Content:View>:View,Primitive {
    let content:Content
    let registry:ScrollRegistry
    var body:Never {preconditionFailure("Scroll reader is a render scope")}
    fileprivate func node(_ budget:Int)->Node {
        let previous=ScrollReadScope.registry
        ScrollReadScope.registry=registry
        defer {ScrollReadScope.registry=previous}
        return resolve(content,budget)
    }
}
@MainActor struct ScrollIDScope<Content:View>:View,Primitive {
    let content:Content
    let identifier:AnyHashable
    var body:Never {preconditionFailure("Scroll item identity is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.scrollID(identifier,resolve(content,budget))}
}

@MainActor struct KeyboardScope<Content:View>:View,Primitive {
    let content:Content
    let shortcut:KeyboardShortcut?
    var body:Never {preconditionFailure("Shortcuts are rendered as AppKit key equivalents")}
    fileprivate func node(_ budget:Int)->Node { .shortcut(shortcut,resolve(content,budget)) }
}

@MainActor struct HiddenLayout<Content: View>: View, Primitive {
    let content: Content
    var body: Never { preconditionFailure("Hidden views retain layout but do not render") }
    fileprivate func node(_ budget: Int) -> Node { .hidden(resolve(content,budget)) }
}

@MainActor private func resolve(_ view: any View, _ budget: Int) -> Node {
    guard budget > 0 else { return .empty }
    if let representable = view as? any NSViewRepresentable { return .platform(AppKitViewPlan(representable)) }
    if let leaf = view as? any Primitive { return leaf.node(budget - 1) }
    return resolve(view.body, budget - 1)
}

extension Never: View, Primitive {
    public var body: Never { fatalError("Never has no body") }
    fileprivate func node(_ budget: Int) -> Node { fatalError("Never has no value") }
}

public struct EmptyView: View, Primitive {
    public init() {}
    public var body: Never { fatalError("EmptyView is primitive") }
    fileprivate func node(_ budget: Int) -> Node { .empty }
}

public struct TupleView<T>: View, Primitive {
    public var value: T
    public init(_ value: T) { self.value = value }
    public var body: Never { fatalError("TupleView is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        if let view = value as? any View { return resolve(view, budget) }
        return .group(Mirror(reflecting: value).children.compactMap {
            guard let v = $0.value as? any View else { return nil }
            return resolve(v, budget)
        })
    }
}

public struct _ConditionalContent<TrueContent,FalseContent> {
    public enum Storage {
        case trueContent(TrueContent)
        case falseContent(FalseContent)
    }
    let storage: Storage
}
extension _ConditionalContent:View,Primitive where TrueContent:View,FalseContent:View {
    public var body: Never { fatalError("Conditional content is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        switch storage {
        case .trueContent(let view): resolve(view, budget)
        case .falseContent(let view): resolve(view, budget)
        }
    }
}

extension Optional: View, Primitive where Wrapped: View {
    public var body: Never { fatalError("Optional content is primitive") }
    fileprivate func node(_ budget: Int) -> Node { self.map { resolve($0, budget) } ?? .empty }
}

public struct AnyView: View, Primitive {
    private let view: any View
    public init<V: View>(_ view: V) { self.view = view }
    public var body: Never { fatalError("AnyView is primitive") }
    fileprivate func node(_ budget: Int) -> Node { resolve(view, budget) }
}
public struct Group<Content> {
    private let content:Content
}
extension Group:View where Content:View {
    public init(@ViewBuilder content:()->Content){self.content=content()}
    public var body:Content {content}
}

public struct HorizontalAlignment: Sendable {
    let kind: Int32
    public static var leading: Self { Self(kind: 0) }
    public static var center: Self { Self(kind: 2) }
    public static var trailing: Self { Self(kind: 1) }
}
public struct VerticalAlignment: Sendable {
    let kind: Int32
    public static var top: Self { Self(kind: 0) }
    public static var center: Self { Self(kind: 2) }
    public static var bottom: Self { Self(kind: 1) }
}

@MainActor struct StackRenderer<Content:View>:View,Primitive {
    let content:Content
    let vertical:Bool
    let gap:Double
    let axis:Int32
    var body:Never {preconditionFailure("Stack layout is primitive")}
    fileprivate func node(_ budget:Int)->Node {.stack(vertical,gap,axis,resolve(content,budget))}
}
@MainActor struct OverlayRenderer<Content:View>:View,Primitive {
    let content:Content
    let alignment:Alignment
    var body:Never {preconditionFailure("Overlay layout is primitive")}
    fileprivate func node(_ budget:Int)->Node {.layers(alignment,resolve(content,budget))}
}
@MainActor struct ZIndexScope<Content:View>:View,Primitive {
    let content:Content
    let value:Double
    var body:Never {preconditionFailure("Z index is consumed during sibling layout")}
    fileprivate func node(_ budget:Int)->Node {
        .zIndex(value.isFinite ? value : 0,resolve(content,budget))
    }
}
@MainActor struct AbsolutePositionScope<Content:View>:View,Primitive {
    let content:Content
    let x:Double,y:Double
    var body:Never {preconditionFailure("Position is a layout attribute")}
    fileprivate func node(_ budget:Int)->Node {.position(x,y,resolve(content,budget))}
}
public struct VStack<Content:View>:View {
    let tree:_VariadicView.Tree<_VStackLayout,Content>
    public init(alignment:HorizontalAlignment = .center,spacing:Double?=nil,@ViewBuilder content:()->Content) {
        tree = .init(.init(alignment:alignment,spacing:spacing.map{.init($0)}),content:content)
    }
    public var body:some View {tree}
}
public struct HStack<Content:View>:View {
    let tree:_VariadicView.Tree<_HStackLayout,Content>
    public init(alignment:VerticalAlignment = .center,spacing:Double?=nil,@ViewBuilder content:()->Content) {
        tree = .init(.init(alignment:alignment,spacing:spacing.map{.init($0)}),content:content)
    }
    public var body:some View {tree}
}

public struct Spacer: View, Primitive {
    private let minLength: Double
    public init(minLength: Double? = nil) { self.minLength = minLength ?? 8 }
    public var body: Never { fatalError("Spacer is primitive") }
    fileprivate func node(_ budget: Int) -> Node { .spacer(minLength) }
}
private struct Padding<Content: View>: View, Primitive {
    let content: Content
    let amount: Double
    var body: Never { fatalError("Padding is primitive") }
    func node(_ budget: Int) -> Node { .inset(amount, resolve(content, budget)) }
}
extension View {
    public func padding(_ length: Double) -> some View { Padding(content: self, amount: length) }
}

@MainActor struct EnvironmentScope<Content:View,Value>: View,Primitive {
    let content:Content
    let path:WritableKeyPath<EnvironmentValues,Value>
    let value:Value
    var body:Never {preconditionFailure("Environment is a rendering scope")}
    fileprivate func node(_ budget:Int)->Node {
        let old=RenderEnvironment.values
        RenderEnvironment.values[keyPath:path]=value
        defer {RenderEnvironment.values=old}
        return resolve(content,budget)
    }
}
@MainActor struct PreferenceWriteScope<Content:View,Key:PreferenceKey>:View,Primitive {
    let content:Content
    let value:Key.Value
    var body:Never {preconditionFailure("Preferences are collected during rendering")}
    fileprivate func node(_ budget:Int)->Node {
        let parent=RenderPreferences.frame
        let child=PreferenceFrame()
        RenderPreferences.frame=child
        let output=resolve(content,budget)
        RenderPreferences.frame=parent
        child.replace(.init(Key.self,value))
        parent?.merge(from:child)
        return output
    }
}
@MainActor struct PreferenceReadScope<Content:View,Key:PreferenceKey>:View,Primitive where Key.Value:Equatable {
    let content:Content
    let perform:(Key.Value)->Void
    var body:Never {preconditionFailure("Preferences are collected during rendering")}
    fileprivate func node(_ budget:Int)->Node {
        let parent=RenderPreferences.frame
        let child=PreferenceFrame()
        RenderPreferences.frame=child
        let output=resolve(content,budget)
        RenderPreferences.frame=parent
        parent?.merge(from:child)
        RenderPreferences.pending?(.init(Key.self,value:child.value(Key.self),perform:perform))
        return output
    }
}

struct FrameConstraint {
    let lowerWidth,idealWidth,upperWidth,lowerHeight,idealHeight,upperHeight: Double?
    let alignment: Alignment
    func extent(_ proposed:Double,lower:Double?,ideal:Double?,upper:Double?)->Double {
        let limit=upper.flatMap { $0.isFinite ? max(0,$0) : nil } ?? proposed
        let floor=lower.flatMap { $0.isFinite ? max(0,$0) : nil } ?? 0
        let value=ideal.flatMap { $0.isFinite ? max(0,$0) : nil } ?? proposed
        return min(proposed,max(min(limit,floor),min(limit,value)))
    }
}
@MainActor struct FrameScope<Content:View>:View,Primitive {
    let content:Content
    let lowerWidth,idealWidth,upperWidth,lowerHeight,idealHeight,upperHeight: Double?
    let alignment:Alignment
    var body:Never {preconditionFailure("frame is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {
        .sized(.init(lowerWidth:lowerWidth,idealWidth:idealWidth,upperWidth:upperWidth,
                     lowerHeight:lowerHeight,idealHeight:idealHeight,upperHeight:upperHeight,
                     alignment:alignment),resolve(content,budget))
    }
}
@MainActor struct EdgesScope<Content:View>:View,Primitive {
    let base:Content
    let insets:EdgeInsets
    var body:Never {preconditionFailure("padding is a layout operation")}
    fileprivate func node(_ budget:Int)->Node {.edges(insets,resolve(base,budget))}
}
@MainActor public struct GeometryReader<Content:View>:View,Primitive {
    private let content:(GeometryProxy)->Content
    public init(@ViewBuilder content:@escaping (GeometryProxy)->Content){self.content=content}
    public var body:Never {preconditionFailure("GeometryReader is resolved by layout")}
    fileprivate func node(_ budget:Int)->Node {
        let env=RenderEnvironment.values
        return .geometry { width,height in
            let old=RenderEnvironment.values
            RenderEnvironment.values=env
            defer {RenderEnvironment.values=old}
            return resolve(content(.init(width:width,height:height)),budget)
        }
    }
}
@MainActor public struct ZStack<Content:View>:View {
    let tree:_VariadicView.Tree<_ZStackLayout,Content>
    public init(alignment:Alignment = .center,@ViewBuilder content:()->Content) {
        tree = .init(.init(alignment:alignment),content:content)
    }
    public var body:some View {tree}
}

public struct LocalizedStringKey: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    let key: String
    public init(_ key: String) { self.key = key }
    public init(stringLiteral value: String) { key = value }
}
public struct Text: View, Primitive {
    fileprivate let text: String
    fileprivate var styles: [NativeTextStyle]
    public init<S: StringProtocol>(_ content: S) { text = String(content); styles=[] }
    public init(verbatim content: String) { text = content; styles=[] }
    public init(_ content: AttributedString) {
        text=String(content.characters)
        var position=0
        var captured:[NativeTextStyle]=[]
        typealias Keys=AttributeScopes.SwiftUIAttributes
        for run in content.runs {
            let width=String(content.characters[run.range]).utf16.count
            let color=run[Keys.ForegroundColorAttribute.self]
            let font=run[Keys.FontAttribute.self]
            if width>0, color != nil || font != nil, captured.count<4096 {
                captured.append(.init(location:position,length:width,color:color,font:font))
            }
            position += width
        }
        styles=captured
    }
    public var body: Never { fatalError("Text is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        let env=RenderEnvironment.values
        var resolved=styles
        if !text.isEmpty && (env.font != nil || env.foregroundColor != nil) {
            resolved.insert(.init(location:0,length:text.utf16.count,color:env.foregroundColor,font:env.font),at:0)
        }
        return .label(text,resolved,env.multilineTextAlignment,env.truncationMode,env.lineLimit,env.nativeTextSelectable)
    }
}
public extension Text {
    private func applying(color:Color?=nil,font:Font?=nil)->Self {
        guard !text.isEmpty else {return self}
        var copy=self
        copy.styles.append(.init(location:0,length:text.utf16.count,color:color,font:font))
        return copy
    }
    func foregroundColor(_ color:Color?)->Self {applying(color:color)}
    func font(_ font:Font?)->Self {applying(font:font)}
    func bold()->Self {applying(font:(styles.last(where:{$0.font != nil})?.font ?? .body).bold())}
    func monospacedDigit()->Self {applying(font:(styles.last(where:{$0.font != nil})?.font ?? .body).tabular())}
    func fontWeight(_ weight:Font.Weight?)->Self {
        applying(font:(styles.last(where:{$0.font != nil})?.font ?? .body).weight(weight ?? .regular))
    }
}
public struct Button<Label: View>: View, Primitive {
    let label: Label
    let action: () -> Void
    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action; self.label = label()
    }
    public var body: Never { fatalError("Button is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        .button(AnyView(label),ButtonStyleScope.current,action,RenderEnvironment.values.tintColor)
    }
}
extension Button where Label == Text {
    public init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(action: action) { Text(verbatim: title.key) }
    }
    public init<S:StringProtocol>(_ title:S,action:@escaping ()->Void) {
        self.init(action:action){Text(title)}
    }
}

@MainActor private struct ScopedButtonStyle<Content:View>: View, Primitive {
    let content:Content
    let style:ButtonPresentation
    var body:Never {preconditionFailure("Button presentation is a render scope")}
    func node(_ budget:Int)->Node {
        let old=ButtonStyleScope.current
        ButtonStyleScope.current=style
        defer {ButtonStyleScope.current=old}
        return resolve(content,budget)
    }
}
public extension View {
    func buttonStyle<S:ButtonStyle>(_ style:S)->some View {
        ScopedButtonStyle(content:self,style:.init(appearance:0) { label,pressed,_ in
            AnyView(style.makeBody(configuration:.init(label:.init(label),isPressed:pressed)))
        })
    }
    func buttonStyle<S:PrimitiveButtonStyle>(_ style:S)->some View {
        let mode:Int32=style is PlainButtonStyle ? 1 : style is BorderedProminentButtonStyle ? 2 : 0
        return ScopedButtonStyle(content:self,style:.init(appearance:mode) { label,_,action in
            AnyView(style.makeBody(configuration:.init(label:.init(label),action:action)))
        })
    }
}

@MainActor private struct ScopedFocus<Content:View>:View,Primitive {
    let content:Content
    let change:(inout FocusedValues)->Void
    let binding:NativeFocusRequest?
    var body:Never {preconditionFailure("Focus scopes render their content directly")}
    func node(_ budget:Int)->Node {
        let previous=FocusRenderScope.offered
        let previousBinding=FocusRenderScope.request
        change(&FocusRenderScope.offered)
        if let binding {FocusRenderScope.request=binding}
        defer {FocusRenderScope.offered=previous;FocusRenderScope.request=previousBinding}
        return resolve(content,budget)
    }
}
public extension View {
    func focusedValue<T>(_ path:WritableKeyPath<FocusedValues,T?>,_ value:T)->some View {
        ScopedFocus(content:self,change:{$0[keyPath:path]=value},binding:nil)
    }
    func focusedValue<T>(_ path:WritableKeyPath<FocusedValues,T?>,_ value:T?)->some View {
        ScopedFocus(content:self,change:{$0[keyPath:path]=value},binding:nil)
    }
    func focused(_ binding:FocusState<Bool>.Binding)->some View {
        ScopedFocus(content:self,change:{_ in},binding:NativeFocusRequest(binding))
    }
    func focused<T:Hashable>(_ binding:FocusState<T?>.Binding,equals value:T)->some View {
        ScopedFocus(content:self,change:{_ in},binding:NativeFocusRequest(binding,equals:value))
    }
}

@MainActor struct SubmitModifierView<Content:View>:View,Primitive {
    let content:Content
    let triggers:SubmitTriggers
    let action:()->Void
    var body:Never {preconditionFailure("Submit actions are attached to native fields")}
    fileprivate func node(_ budget:Int)->Node {
        let previous=SubmitScope.action
        if triggers.contains(.text) {SubmitScope.action={previous?();action()}}
        defer {SubmitScope.action=previous}
        return resolve(content,budget)
    }
}
@MainActor private struct FieldEvents {
    var onEditingChanged:((Bool)->Void)?
    var plain:Bool=false
    var onSubmit:(()->Void)?
}
public struct TextField<Label:View>:View,Primitive {
    private let label:Label
    private let text:Binding<String>
    private var onEditingChanged:((Bool)->Void)?
    private var onCommit:(()->Void)?
    public init(text:Binding<String>,@ViewBuilder label:()->Label) {
        self.text=text;self.label=label()
    }
    public var body:Never {fatalError("TextField is primitive")}
    fileprivate func node(_ budget:Int)->Node {
        let routed=SubmitScope.action,commit=onCommit
        let action:(()->Void)? = routed != nil || commit != nil ? {commit?();routed?()} : nil
        return .field(resolve(label,budget).caption,text,FocusRenderScope.offered,FocusRenderScope.request,
            .init(onEditingChanged:onEditingChanged,plain:RenderEnvironment.values.nativePlainField,onSubmit:action))
    }
}
extension TextField where Label==Text {
    public init(_ title:LocalizedStringKey,text:Binding<String>,onEditingChanged:@escaping (Bool)->Void,
                onCommit:@escaping ()->Void) {
        self.init(text:text){Text(title)}
        self.onEditingChanged=onEditingChanged
        self.onCommit=onCommit
    }
    public init(_ title:LocalizedStringKey,text:Binding<String>) {
        self.init(text:text){Text(title)}
    }
}
public struct ForEach<Data:RandomAccessCollection,ID:Hashable,Content> {
    public var data: Data
    public var content: (Data.Element) -> Content
    private let id: KeyPath<Data.Element, ID>
}
extension ForEach:View,Primitive where Content:View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.data = data; self.content = content; self.id = id
    }
    public var body: Never { fatalError("ForEach is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        // Deduplicate within a bounded render; this checkpoint does not preserve row-level state across moves.
        var seen = Set<ID>()
        return .group(data.prefix(512).compactMap { element in
            guard seen.insert(element[keyPath: id]).inserted else { return nil }
            return resolve(content(element), budget)
        })
    }
}

@MainActor @dynamicMemberLookup @propertyWrapper
@frozen public struct Binding<Value> {
    // Keep the transaction word and location word before the value payload.
    private let transactionStorage: AnyObject?
    private let location: BindingLocation<Value>?
    private let initialValue: Value
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        transactionStorage = nil; location = BindingLocation(get:get,set:set); initialValue = get()
    }
    public var wrappedValue: Value {
        get { location?.get() ?? initialValue }
        nonmutating set { location?.set(newValue) }
    }
    public var projectedValue: Self { self }
    public static func constant(_ value: Value) -> Self { Self(get: { value }, set: { _ in }) }
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
        Binding<Subject>(get: { wrappedValue[keyPath: keyPath] }, set: { subject in
            var copy = wrappedValue
            copy[keyPath: keyPath] = subject
            wrappedValue = copy
        })
    }
}

@MainActor @usableFromInline final class BindingLocation<T> {
    let get: () -> T
    let set: (T) -> Void
    init(get: @escaping () -> T, set: @escaping (T) -> Void) { self.get = get; self.set = set }
}
@MainActor @usableFromInline class StateStorage {
    var observers: [ObjectIdentifier: () -> Void] = [:]
    func access() { RenderWatch.current?(self) }
    func changed() { for action in Array(observers.values) { action() } }
}
@MainActor @usableFromInline final class StateValue<T>: StateStorage {
    var value: T
    init(_ value: T) { self.value = value }
}
@MainActor private enum RenderWatch {
    static var current: ((StateStorage) -> Void)?
}
@MainActor @propertyWrapper @frozen public struct State<Value> {
    private let initialValue: Value
    private let storage: StateValue<Value>?
    public init(wrappedValue value: Value) { initialValue = value; storage = StateValue(value) }
    public var wrappedValue: Value {
        get { storage?.access(); return storage?.value ?? initialValue }
        nonmutating set { storage?.value = newValue; storage?.changed() }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}

@MainActor private func measure(_ node:Node,_ budget:Int)->(Double,Double) {
    guard budget>0 else {return (0,0)}
    switch node {
    case .empty:return (0,0)
    case .hidden(let child),.shortcut(_,let child),.position(_,_,let child),.zIndex(_,let child),.safeArea(_,_,let child),.scrollID(_,let child),.idealSize(_,_,let child),.frontOverlay(_,let child,_),.aspect(_,_,let child),.background(_,let child,_):return measure(child,budget-1)
    case .spacer(let h):return (0,valid(h))
    case .label(let text,_,_,_,_,_):return (max(8,Double(text.utf16.count)*8+8),28)
    case .field:return (120,RenderEnvironment.values.controlSize.scaledHeight)
    case .button:return (90,RenderEnvironment.values.controlSize.scaledHeight)
    case .platform:return (120,36)
    case .geometry:return (160,96)
    case .inset(let v,let child):
        let (w,h)=measure(child,budget-1)
        return (w+valid(v)*2,h+valid(v)*2)
    case .edges(let e,let child):
        let (w,h)=measure(child,budget-1)
        return (w+valid(e.leading.native)+valid(e.trailing.native),h+valid(e.top.native)+valid(e.bottom.native))
    case .sized(let frame,let child):
        let (w,h)=measure(child,budget-1)
        let xc=max(w,frame.lowerWidth ?? 0,frame.idealWidth ?? 0)
        let yc=max(h,frame.lowerHeight ?? 0,frame.idealHeight ?? 0)
        return (frame.extent(xc,lower:frame.lowerWidth,ideal:frame.idealWidth,upper:frame.upperWidth),
                frame.extent(yc,lower:frame.lowerHeight,ideal:frame.idealHeight,upper:frame.upperHeight))
    case .layers(_,let child):
        return child.children.map {measure($0,budget-1)}.reduce((0,0)){(max($0.0,$1.0),max($0.1,$1.1))}
    case .group(let elements):
        return elements.map {measure($0,budget-1)}.reduce((0,0)){(max($0.0,$1.0),$0.1+$1.1)}
    case .stack(let vertical,let gap,_,let child):
        let pieces=child.children.map{measure($0,budget-1)}
        let spacing=valid(gap)*Double(max(0,pieces.count-1))
        if vertical {return (pieces.reduce(0){max($0,$1.0)},pieces.reduce(spacing){$0+$1.1})}
        return (pieces.reduce(spacing){$0+$1.0},pieces.reduce(0){max($0,$1.1)})
    }
}

@MainActor private extension Node {
    var children: [Node] {
        switch self {
        case .group(let nodes): nodes.flatMap { $0.children }
        case .empty: []
        default: [self]
        }
    }
    var caption: String {
        switch self {
        case .label(let text,_,_,_,_,_): text
        case .inset(_, let child), .stack(_, _, _, let child), .edges(_,let child), .sized(_,let child), .layers(_,let child),.shortcut(_,let child),.position(_,_,let child),.zIndex(_,let child),.safeArea(_,_,let child),.scrollID(_,let child),.idealSize(_,_,let child),.frontOverlay(_,let child,_),.aspect(_,_,let child),.background(_,let child,_): child.caption
        case .group(let nodes): nodes.lazy.map(\.caption).filter { !$0.isEmpty }.joined(separator: " ")
        default: ""
        }
    }
    var siblingZ:Double {
        if case .zIndex(let value,_) = self {return value}
        return ZIndexTraitKey.defaultValue
    }
    var spacer: Double? {
        if case .spacer(let value) = self { return valid(value) }
        if case .hidden(let child) = self {return child.spacer}
        return nil
    }
}

private func valid(_ d: Double) -> Double { d.isFinite ? max(0, d) : 0 }
struct Rect {
    var x, y, w, h: Double
    func inset(_ by: Double) -> Rect {
        let a = min(valid(by), min(w, h) / 2)
        return Rect(x: x+a, y: y+a, w: w-2*a, h: h-2*a)
    }
}
@MainActor private enum LayoutGeometry {
    static var viewBounds:Rect?
    static var safeBounds:Rect?
    static var capture:((AnyHashable,Rect)->Void)?
}
private struct Leaf {
    let kind: Int32
    let text: String
    let rect: Rect
    let alignment: Int32
    let event: ((String?) -> Void)?
    var styles: [NativeTextStyle] = []
    var platform: AppKitViewPlan?
    var appearance: Int32 = 0
    var textBreakMode:Int32 = 0
    var textLineLimit:Int32=0
    var selectable:Bool=false
    var buttonTint:Color?
    var shortcut:KeyboardShortcut?
    var focusValues: FocusedValues?
    var focusRequest: NativeFocusRequest?
    var fieldEvents:FieldEvents?
}
@MainActor private func layout(_ node: Node, _ box: Rect, _ alignment: Int32, _ output: inout [Leaf], _ pressed: Set<Int>) {
    guard output.count < 4096 else { return }
    switch node {
    case .empty, .spacer, .hidden: return
    case .aspect(let hint,let mode,let child):
        let estimated=measure(child,64)
        let ratio=hint ?? (estimated.1>0 ? estimated.0/estimated.1 : 1)
        guard ratio.isFinite,ratio>0,box.w>0,box.h>0 else {return}
        let fitWidth=box.w/box.h<=ratio
        let useWidth=mode == .fit ? fitWidth : !fitWidth
        let w=min(8192,useWidth ? box.w : box.h*ratio)
        let h=min(8192,useWidth ? box.w/ratio : box.h)
        layout(child,.init(x:box.x+(box.w-w)/2,y:box.y+(box.h-h)/2,w:w,h:h),alignment,&output,pressed)
    case .idealSize(let horizontal,let vertical,let child):
        let ideal=measure(child,64)
        let w=horizontal ? min(8192,ideal.0) : box.w
        let h=vertical ? min(8192,ideal.1) : box.h
        let x=box.x+(alignment==1 ? box.w-w : alignment==2 ? (box.w-w)/2 : 0)
        layout(child,.init(x:x,y:box.y,w:w,h:h),alignment,&output,pressed)
    case .background(let align,let base,let back):
        let (wantW,wantH)=measure(back,64)
        let w=min(box.w,wantW),h=min(box.h,wantH)
        let ax=align.horizontal.kind,ay=align.vertical.kind
        let x=box.x+(ax==1 ? box.w-w : ax==2 ? (box.w-w)/2 : 0)
        let y=box.y+(ay==1 ? box.h-h : ay==2 ? (box.h-h)/2 : 0)
        layout(back,.init(x:x,y:y,w:w,h:h),ax,&output,pressed)
        layout(base,box,alignment,&output,pressed)
    case .frontOverlay(let align,let base,let front):
        layout(base,box,alignment,&output,pressed)
        let (wantW,wantH)=measure(front,64)
        let w=min(box.w,wantW),h=min(box.h,wantH)
        let ax=align.horizontal.kind,ay=align.vertical.kind
        let x=box.x+(ax==1 ? box.w-w : ax==2 ? (box.w-w)/2 : 0)
        let y=box.y+(ay==1 ? box.h-h : ay==2 ? (box.h-h)/2 : 0)
        layout(front,.init(x:x,y:y,w:w,h:h),ax,&output,pressed)
    case .scrollID(let id,let child):
        LayoutGeometry.capture?(id,box)
        layout(child,box,alignment,&output,pressed)
    case .safeArea(let regions,let edges,let child):
        guard regions.contains(.container), let full=LayoutGeometry.viewBounds,let safe=LayoutGeometry.safeBounds else {
            layout(child,box,alignment,&output,pressed);return
        }
        let left=edges.contains(.leading) && box.x<=safe.x+0.01 ? min(full.x,box.x):box.x
        let top=edges.contains(.top) && box.y<=safe.y+0.01 ? min(full.y,box.y):box.y
        let right=edges.contains(.trailing) && box.x+box.w>=safe.x+safe.w-0.01 ? max(full.x+full.w,box.x+box.w):box.x+box.w
        let bottom=edges.contains(.bottom) && box.y+box.h>=safe.y+safe.h-0.01 ? max(full.y+full.h,box.y+box.h):box.y+box.h
        layout(child,.init(x:left,y:top,w:right-left,h:bottom-top),alignment,&output,pressed)
    case .shortcut(let shortcut,let child):
        let start=output.count
        layout(child,box,alignment,&output,pressed)
        for i in start..<output.count where output[i].kind==2 {output[i].shortcut=shortcut}
    case .position(let x,let y,let child):
        let proposed=measure(child,64)
        let w=min(box.w,proposed.0),h=min(box.h,proposed.1)
        let cornerX=(x.isFinite ? x : box.w/2)-w/2
        let cornerY=(y.isFinite ? y : box.h/2)-h/2
        layout(child,.init(x:box.x+cornerX,y:box.y+cornerY,w:w,h:h),alignment,&output,pressed)
    case .zIndex(_,let child): layout(child,box,alignment,&output,pressed)
    case .inset(let padding, let child): layout(child, box.inset(padding), alignment, &output, pressed)
    case .edges(let insets,let child):
        let left=min(valid(insets.leading.native),box.w)
        let right=min(valid(insets.trailing.native),box.w-left)
        let top=min(valid(insets.top.native),box.h)
        let bottom=min(valid(insets.bottom.native),box.h-top)
        layout(child,.init(x:box.x+left,y:box.y+top,w:box.w-left-right,h:box.h-top-bottom),alignment,&output,pressed)
    case .geometry(let draw):
        layout(draw(box.w,box.h),box,alignment,&output,pressed)
    case .sized(let frame,let child):
        let w=frame.extent(box.w,lower:frame.lowerWidth,ideal:frame.idealWidth,upper:frame.upperWidth)
        let h=frame.extent(box.h,lower:frame.lowerHeight,ideal:frame.idealHeight,upper:frame.upperHeight)
        let ax=frame.alignment.horizontal.kind
        let ay=frame.alignment.vertical.kind
        let x=box.x+(ax==2 ? (box.w-w)/2 : ax==1 ? box.w-w : 0)
        let y=box.y+(ay==2 ? (box.h-h)/2 : ay==1 ? box.h-h : 0)
        layout(child,.init(x:x,y:y,w:w,h:h),ax,&output,pressed)
    case .layers(let alignment,let child):
        let ordered=child.children.enumerated().sorted {
            let a=$0.element.siblingZ,b=$1.element.siblingZ
            return a==b ? $0.offset<$1.offset : a<b
        }
        for (_,layer) in ordered {layout(layer,box,alignment.horizontal.kind,&output,pressed)}
    case .group: layout(.stack(true, 0, alignment, node), box, alignment, &output, pressed)
    case .stack(let vertical, let spacing, let align, let content):
        let children = content.children
        guard !children.isEmpty else { return }
        let dimension = vertical ? box.h : box.w
        let gap = children.count > 1 ? min(valid(spacing), dimension / Double(children.count - 1)) : 0
        let available = max(0, dimension - gap * Double(children.count - 1))
        let spacers = children.compactMap(\.spacer)
        let minSpace = spacers.reduce(0) { $0 + min(available, $1) }
        let controls = children.count - spacers.count
        let control = controls == 0 ? 0 : min(vertical && !spacers.isEmpty ? 34 : available, max(0, available - minSpace) / Double(controls))
        let flex = spacers.isEmpty ? 0 : max(0, available - control * Double(controls) - minSpace) / Double(spacers.count)
        var cursor = 0.0
        for child in children {
            let size = min(max(0, dimension - cursor), child.spacer.map { min(available, $0) + flex } ?? control)
            let height = vertical ? size : min(32, box.h)
            let yOffset = vertical ? cursor : align == 1 ? box.h-height : align == 2 ? (box.h-height)/2 : 0
            let region = Rect(x: box.x + (vertical ? 0 : cursor), y: box.y + yOffset, w: vertical ? box.w : size, h: height)
            layout(child, region, vertical ? align : alignment, &output, pressed)
            cursor += size + gap
        }
    case .label(let label,let styles,let textAlignment,let truncation,let lineLimit,let selectable):
        var textBox=box
        if let lineLimit {textBox.h=min(textBox.h,Double(lineLimit)*20)}
        output.append(Leaf(kind:1,text:label,rect:textBox,alignment:textAlignment.native,event:nil,
            styles:styles,textBreakMode:truncation.native,textLineLimit:Int32(lineLimit ?? 0),selectable:selectable))
    case .platform(let plan):
        output.append(Leaf(kind:4,text:"",rect:box,alignment:alignment,event:nil,platform:plan))
    case .button(let label, let style, let action,let tint):
        let rendered=resolve(style.body(label,pressed.contains(output.count),action),64)
        output.append(Leaf(kind:2,text:rendered.caption,rect:box,alignment:alignment,event:{_ in action()},
                           appearance:style.appearance,buttonTint:tint))
    case .field(_, let binding, let values, let request,let fieldEvents):
        output.append(Leaf(kind:3,text:binding.wrappedValue,rect:box,alignment:alignment,
            event:{if let value=$0 {binding.wrappedValue=value}},focusValues:values,focusRequest:request,fieldEvents:fieldEvents))
    }
}

@MainActor func commandEntries(_ view:AnyView)->[CommandMenuRow] {
    var items:[CommandMenuRow]=[]
    func collect(_ node:Node,_ budget:Int) {
        guard budget>0,items.count<256 else {return}
        switch node {
        case .button(let text,_,let perform,_):
            items.append(.init(title:resolve(text,32).caption,action:perform))
        case .label(let title,_,_,_,_,_):
            items.append(.init(title:title,action:nil))
        case .group(let children):for child in children {collect(child,budget-1)}
        case .stack(_,_,_,let child),.layers(_,let child),.inset(_,let child),
             .edges(_,let child),.sized(_,let child),.zIndex(_,let child),.shortcut(_,let child):collect(child,budget-1)
        default:break
        }
    }
    collect(resolve(view,128),128)
    return items
}
@MainActor private protocol EventReceiver: AnyObject { func event(_ index: Int32, _ value: String?) }
@MainActor private final class EventRelay { weak var receiver: (any EventReceiver)? }
private final class NativeHandle: @unchecked Sendable {
    let raw: OpaquePointer
    let relay: Unmanaged<EventRelay>
    init(_ raw: OpaquePointer, _ relay: Unmanaged<EventRelay>) { self.raw = raw; self.relay = relay }
    deinit {
        let pointer = UInt(bitPattern: raw), context = UInt(bitPattern: relay.toOpaque())
        Task { @MainActor in
            pdui_destroy(OpaquePointer(bitPattern: pointer))
            if let ptr = UnsafeRawPointer(bitPattern: context) { Unmanaged<EventRelay>.fromOpaque(ptr).release() }
        }
    }
}

@MainActor public final class PDWindow<Content: View>: EventReceiver {
    public var rootView: Content { didSet { invalidate() } }
    private var owner: NativeHandle?
    private var handle: OpaquePointer? { owner?.raw }
    private var width, height: Int32
    private var leaves: [Leaf] = []
    private var documentFrames:[AnyHashable:Rect]=[:]
    private var mounted: [Int:(ObjectIdentifier,any MountedAppKitView)] = [:]
    private var observations: [StateStorage] = []
    private var pressedButtons:Set<Int> = []
    private var preferences:[PreferenceObservation]=[]
    private var observableSubscriptions:[ObjectIdentifier:AnyCancellable]=[:]
    private var focusedSlot:Int? = nil
    private var focusedRequest:NativeFocusRequest?
    private var activeValues=FocusedValues()
    private var phase = false
    private var dirty = false
    private var pendingAnimation:RenderAnimation.Selection?

    public init?(title: String, width: Int32 = 460, height: Int32 = 260, rootView: Content) {
        guard (100...4096).contains(width), (80...4096).contains(height) else { return nil }
        self.width = width; self.height = height; self.rootView = rootView
        let relay = EventRelay()
        relay.receiver = self
        let retained = Unmanaged.passRetained(relay)
        guard let raw = title.withCString({ pdui_create($0, width, height, retained.toOpaque(), { context, index, value in
            guard let context else { return }
            MainActor.assumeIsolated {
                let relay = Unmanaged<EventRelay>.fromOpaque(context).takeUnretainedValue()
                relay.receiver?.event(index, value.map { String(cString: $0) })
            }
        }) }) else { retained.release(); return nil }
        owner = NativeHandle(raw, retained)
        invalidate()
    }

    init?(embeddingIn parent:PackedAppKit.NSView,rootView:Content) {
        width=320;height=180;self.rootView=rootView
        let relay=EventRelay()
        relay.receiver=self
        let retained=Unmanaged.passRetained(relay)
        let raw=Unmanaged.passUnretained(parent).toOpaque()
        guard let backend=pdui_create_embedded(raw,width,height,retained.toOpaque(), { context,index,value in
            guard let context else {return}
            MainActor.assumeIsolated {
                let relay=Unmanaged<EventRelay>.fromOpaque(context).takeUnretainedValue()
                relay.receiver?.event(index,value.map {String(cString:$0)})
            }
        }) else {retained.release();return nil}
        owner=NativeHandle(backend,retained)
        invalidate()
    }
    func scrollFrame(_ id:AnyHashable)->Rect? {documentFrames[id]}
    @_spi(Testing) public func testLeafFrame(_ index:Int)->(Double,Double,Double,Double)? {
        guard leaves.indices.contains(index) else {return nil}
        let r=leaves[index].rect
        return (r.x,r.y,r.w,r.h)
    }
    func preferredDocumentSize()->(width:Double,height:Double) {
        let size=measure(resolve(rootView,128),128)
        return (width:min(8192,max(0,size.0+24)),height:min(8192,max(0,size.1+24)))
    }
    func resizeEmbedded(width:Double,height:Double) {
        guard let handle,width.isFinite,height.isFinite else {return}
        self.width=Int32(max(0,min(8192,width)))
        self.height=Int32(max(0,min(8192,height)))
        pdui_resize(handle,self.width,self.height)
        invalidate()
    }

    // Disconnect event delivery before scheduling native view disposal on the main actor.
    public func close() {
        phase=true
        defer {phase=false}
        let id = ObjectIdentifier(self)
        for state in observations { state.observers.removeValue(forKey: id) }
        observations.removeAll()
        for item in mounted.values {item.1.dismantle()}
        mounted.removeAll()
        preferences.removeAll()
        observableSubscriptions.removeAll()
        checkFocus(-1)
        leaves.removeAll()
        owner?.relay.takeUnretainedValue().receiver = nil
        owner = nil
    }

    public func run() { if let handle { pdui_run(handle) } }
    public var isVisible: Bool { handle.map { pdui_is_visible($0) == 1 } ?? false }

    private func checkFocus(_ native:Int32) {
        let slot = leaves.indices.contains(Int(native)) && leaves[Int(native)].kind==3 ? Int(native) : nil
        let values=slot.flatMap {leaves[$0].focusValues} ?? FocusedValues()
        let request=slot.flatMap {leaves[$0].focusRequest}
        let changed=slot != focusedSlot
        let refreshed=values.requiresRefresh(from:activeValues)
        if changed {focusedRequest?.set(false)}
        focusedSlot=slot
        focusedRequest=request
        activeValues=values
        if changed {request?.set(true)}
        if changed || refreshed {dirty=true}
    }
    fileprivate func event(_ index: Int32, _ value: String?) {
        guard !phase else {return}
        if index < 0 {
            let slot=Int(-Int64(index)-1)
            guard leaves.indices.contains(slot),leaves[slot].kind==3 else {return}
            phase=true
            if value=="gain" || value=="loss" {leaves[slot].fieldEvents?.onEditingChanged?(value=="gain")}
            checkFocus(value=="gain" ? Int32(slot) : (handle.map {pdui_focused_index($0)} ?? -1))
            phase=false
            if dirty {invalidate()}
            return
        }
        guard leaves.indices.contains(Int(index)) else {return}
        if leaves[Int(index)].kind == 2, let value {
            if value=="pd-button-press" { if pressedButtons.insert(Int(index)).inserted {invalidate()} }
            else if value=="pd-button-release" { if pressedButtons.remove(Int(index)) != nil {invalidate()} }
            return
        }
        if leaves[Int(index)].kind==3,value==nil {
            guard let action=leaves[Int(index)].fieldEvents?.onSubmit else {return}
            phase=true;action();phase=false
            invalidate()
            return
        }
        guard let event=leaves[Int(index)].event else {return}
        phase = true
        event(value)
        phase = false
        invalidate()
    }

    private func invalidate() {
        guard handle != nil else { return }
        dirty = true
        switch RenderAnimation.current {
        case .inherited:break
        default:pendingAnimation=RenderAnimation.current
        }
        guard !phase else { return }
        // Detect mutation-during-render without spinning forever or leaving stale callbacks active.
        for _ in 0..<8 where dirty {
            dirty = false
            render()
        }
    }

    private func render() {
        guard let handle else { return }
        phase = true
        defer { phase = false }
        let outsideAnimation=RenderAnimation.current
        if let requested=pendingAnimation {RenderAnimation.current=requested;pendingAnimation=nil}
        defer {RenderAnimation.current=outsideAnimation}
        let id = ObjectIdentifier(self)
        for state in observations { state.observers.removeValue(forKey: id) }
        observations.removeAll(keepingCapacity: true)
        let oldWatch = RenderWatch.current
        RenderWatch.current = { state in
            guard state.observers[id] == nil else { return }
            state.observers[id] = { [weak self] in self?.invalidate() }
            self.observations.append(state)
        }
        defer { RenderWatch.current = oldWatch }
        let oldActive=FocusRenderScope.active,oldOffered=FocusRenderScope.offered
        let oldRequest=FocusRenderScope.request
        FocusRenderScope.active=activeValues
        FocusRenderScope.offered=FocusedValues()
        FocusRenderScope.request=nil
        defer { FocusRenderScope.active=oldActive;FocusRenderScope.offered=oldOffered;FocusRenderScope.request=oldRequest }
        let priorRegistration=RenderObservable.register
        var nextSubscriptions:[ObjectIdentifier:AnyCancellable]=[:]
        RenderObservable.register={ [weak self] id, subscribe in
            guard let self,nextSubscriptions[id]==nil else {return}
            nextSubscriptions[id]=self.observableSubscriptions[id] ?? subscribe { [weak self] in
                Task { @MainActor in self?.invalidate() }
            }
        }
        defer {RenderObservable.register=priorRegistration}
        let outsideEnvironment=RenderEnvironment.values
        let outsideFrame=RenderPreferences.frame,outsidePending=RenderPreferences.pending
        RenderEnvironment.values=EnvironmentValues()
        RenderEnvironment.values.installDismiss { [weak self] in
            guard let handle=self?.handle else {return}
            pdui_dismiss(handle)
        }
        RenderEnvironment.values.colorScheme = pd_sui_dark_appearance() == 1 ? .dark : .light
        RenderPreferences.frame=PreferenceFrame()
        var reports:[PreferenceObservation]=[]
        RenderPreferences.pending={ reports.append($0) }
        defer {
            RenderEnvironment.values=outsideEnvironment
            RenderPreferences.frame=outsideFrame
            RenderPreferences.pending=outsidePending
        }
        var next: [Leaf] = []
        let full=Rect(x:0,y:0,w:Double(width),h:Double(height)),safe=full.inset(12)
        let before=(LayoutGeometry.viewBounds,LayoutGeometry.safeBounds,LayoutGeometry.capture)
        LayoutGeometry.viewBounds=full
        LayoutGeometry.safeBounds=safe
        var frames:[AnyHashable:Rect]=[:]
        LayoutGeometry.capture={ if frames[$0]==nil {frames[$0]=$1} }
        layout(resolve(rootView,128),safe,0,&next,pressedButtons)
        (LayoutGeometry.viewBounds,LayoutGeometry.safeBounds,LayoutGeometry.capture)=before
        documentFrames=frames
        pressedButtons=pressedButtons.filter { next.indices.contains($0) && next[$0].kind==2 }
        guard self.handle == handle else { return }
        leaves = next
        for i in Array(mounted.keys) {
            if let old=mounted[i], !next.indices.contains(i) || next[i].platform?.type != old.0 {
                old.1.dismantle()
                mounted.removeValue(forKey:i)
            }
        }
        pdui_begin(handle)
        for (i, leaf) in next.enumerated() {
            let f = leaf.rect
            if let plan=leaf.platform {
                let instance: any MountedAppKitView
                if let current=mounted[i] {instance=current.1}
                else {instance=plan.make();mounted[i]=(plan.type,instance)}
                let address=Unmanaged.passUnretained(instance.native).toOpaque()
                if let fitted=instance.fittedSize(f.w,f.h),fitted.width.native.isFinite,fitted.height.native.isFinite {
                    pdui_attach_native_view(handle,Int32(i),address,f.x,f.y,max(0,min(8192,fitted.width.native)),max(0,min(8192,fitted.height.native)))
                } else {pdui_attach_native_view(handle,Int32(i),address,f.x,f.y,f.w,f.h)}
                plan.update(instance)
                continue
            }
            leaf.text.withCString { pdui_leaf(handle, Int32(i), leaf.kind, $0, f.x, f.y, f.w, f.h, leaf.alignment) }
            if leaf.kind == 2 {
                pdui_button_style(handle,Int32(i),leaf.appearance)
                if let tint=leaf.buttonTint {
                    let rgba=tint.channels
                    pdui_button_tint(handle,Int32(i),rgba[0],rgba[1],rgba[2],rgba[3])
                }
                if let shortcut=leaf.shortcut {
                    String(shortcut.key.character).withCString {
                        pdui_set_shortcut(handle,Int32(i),$0,UInt(bitPattern:shortcut.modifiers.rawValue))
                    }
                } else {pdui_set_shortcut(handle,Int32(i),nil,0)}
            }
            if leaf.kind == 3 {pdui_field_style(handle,Int32(i),leaf.fieldEvents?.plain == true ? 1 : 0)}
            if leaf.kind == 1 {
                let rows=leaf.styles.map {
                    PDLabelSpan(location: $0.location, length: $0.length, red: $0.red, green: $0.green,
                                blue: $0.blue, alpha: $0.alpha, fontSize: $0.fontSize, flags: $0.flags)
                }
                rows.withUnsafeBufferPointer { pdui_apply_label_styles(handle, Int32(i), $0.baseAddress, $0.count) }
                pdui_label_text_metrics(handle,Int32(i),leaf.textBreakMode)
                pdui_label_line_limit(handle,Int32(i),leaf.textLineLimit)
                pdui_label_selectable(handle,Int32(i),leaf.selectable ? 1 : 0)
            }
        }
        pdui_end(handle)
        let measured=pdui_focused_index(handle)
        if let requested=next.firstIndex(where:{$0.focusRequest?.wanted()==true}), requested != Int(measured) {
            _=pdui_focus_field(handle,Int32(requested))
        } else if let slot=focusedSlot, measured==Int32(slot),next.indices.contains(slot),
                  let binding=next[slot].focusRequest,!binding.wanted() {
            _=pdui_focus_field(handle,-1)
        }
        checkFocus(pdui_focused_index(handle))
        observableSubscriptions=nextSubscriptions
        let old=preferences
        preferences=reports
        for (index,report) in reports.enumerated() {
            report.notification(old.indices.contains(index) ? old[index] : nil)
        }
    }

    @_spi(Testing) public func testSelectable(_ index:Int32)->Bool {
        handle.map{pdui_test_selectable($0,index)==1} ?? false
    }
    @_spi(Testing) public func testLineLimit(_ index:Int32)->Int32 {
        handle.map {pdui_test_line_limit($0,index)} ?? -1
    }
    @_spi(Testing) public func testLabelMetrics(_ index:Int32)->(Int32,Int32)? {
        guard let handle else {return nil}
        var alignment:Int32=0,breakMode:Int32=0
        guard pdui_test_label_metrics(handle,index,&alignment,&breakMode)==1 else {return nil}
        return (alignment,breakMode)
    }
    @_spi(Testing) public func testSubmit(_ index:Int32)->Bool {handle.map {pdui_test_submit($0,index)==1} ?? false}
    @_spi(Testing) public func testShortcut(_ key:KeyEquivalent,modifiers:EventModifiers,index:Int32)->Bool {
        guard let handle else {return false}
        return String(key.character).withCString {pdui_test_shortcut(handle,index,$0,UInt(bitPattern:modifiers.rawValue))==1}
    }
    @_spi(Testing) public func click(_ i: Int32) -> Bool { handle.map { pdui_click($0, i) == 1 } ?? false }
    @_spi(Testing) public func type(_ text: String, at i: Int32) -> Bool {
        guard let handle else { return false }
        return text.withCString { pdui_type(handle, i, $0) == 1 }
    }
    @_spi(Testing) public func hasText(_ text: String, at i: Int32) -> Bool {
        guard let handle else { return false }
        return text.withCString { pdui_text_equals(handle, i, $0) == 1 }
    }
    @_spi(Testing) public func nativeStyle(atUTF16 index: Int, label: Int32) -> UInt32 {
        guard let handle else { return 0 }
        return pdui_label_style_bits(handle,label,index)
    }

    @_spi(Testing) public func press(_ pressed:Bool,at i:Int32)->Bool {
        guard let handle else {return false}
        return pdui_button_highlight(handle,i,pressed ? 1 : 0)==1
    }
    @_spi(Testing) public func nativeButtonStyle(at i:Int32)->Int32 {
        guard let handle else {return -1}
        return pdui_native_button_style(handle,i)
    }

    @_spi(Testing) public func testAccessibility(_ property:Int32)->String? {
        for (_,instance) in mounted.values {
            if let value=pd_sui_accessibility_test(instance.native,property) {return String(cString:value)}
        }
        return nil
    }
    @_spi(Testing) public func testAccessibilityAdjustment(_ direction:Int32)->Bool {
        mounted.values.contains {pd_sui_accessibility_test_adjust($0.1.native,direction)==1}
    }

    func testTransition()->(Double,Double)? {
        for (_,instance) in mounted.values {
            var x=0.0,alpha=0.0
            if pd_sui_transition_probe(instance.native,&x,&alpha)==1 {return (x,alpha)}
        }
        return nil
    }

    @_spi(Testing) public func testNativeScrollY()->Double? {
        for instance in mounted.values {
            if let view=instance.1.native as? NSScrollView {return pd_sui_observe_scroll_y(view)}
        }
        return nil
    }
    @_spi(Testing) public func testNativeScroll(toY y:Double)->Double? {
        for instance in mounted.values {
            if let view=instance.1.native as? NSScrollView {return pd_sui_test_scroll(view,y)}
        }
        return nil
    }
    @_spi(Testing) public func testNativeEditor(_ text:String,type:Bool=false)->Bool {
        var bytes=Array(text.utf8)
        let count=bytes.count
        bytes.append(0)
        for instance in mounted.values {
            if let view=instance.1.native as? NSScrollView {
                return bytes.withUnsafeBufferPointer { data in
                    (type ? pd_editor_test_type(view,data.baseAddress!,count) : pd_editor_test_matches(view,data.baseAddress!,count)) == 1
                }
            }
        }
        return false
    }
    @_spi(Testing) public func nativeFocusedIndex()->Int32 {handle.map {pdui_focused_index($0)} ?? -1}

}
