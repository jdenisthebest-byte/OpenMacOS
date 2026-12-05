// Clean-room SwiftUI subset for rebuilt PureDarwin apps. Rendering is main-actor only.
import CSwiftUIBackend
import Foundation

@MainActor public protocol View {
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
    case inset(Double, Node)
    case spacer(Double)
    case label(String, [NativeTextStyle])
    case platform(AppKitViewPlan)
    case button(String, () -> Void)
    case field(String, Binding<String>)
}

@MainActor private protocol Primitive { func node(_ budget: Int) -> Node }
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

public struct _ConditionalContent<TrueContent: View, FalseContent: View>: View, Primitive {
    public enum Storage {
        case trueContent(TrueContent)
        case falseContent(FalseContent)
    }
    let storage: Storage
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
public struct Group<Content: View>: View {
    public var body: Content
    public init(@ViewBuilder content: () -> Content) { body = content() }
}

public struct HorizontalAlignment: Sendable {
    fileprivate let kind: Int32
    public static var leading: Self { Self(kind: 0) }
    public static var center: Self { Self(kind: 2) }
    public static var trailing: Self { Self(kind: 1) }
}
public struct VerticalAlignment: Sendable {
    fileprivate let kind: Int32
    public static var top: Self { Self(kind: 0) }
    public static var center: Self { Self(kind: 2) }
    public static var bottom: Self { Self(kind: 1) }
}

public struct VStack<Content: View>: View, Primitive {
    private let content: Content
    private let alignment: HorizontalAlignment
    private let spacing: Double?
    public init(alignment: HorizontalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment; self.spacing = spacing; self.content = content()
    }
    public var body: Never { fatalError("VStack is primitive") }
    fileprivate func node(_ budget: Int) -> Node { .stack(true, spacing ?? 8, alignment.kind, resolve(content, budget)) }
}
public struct HStack<Content: View>: View, Primitive {
    private let content: Content
    private let alignment: VerticalAlignment
    private let spacing: Double?
    public init(alignment: VerticalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment; self.spacing = spacing; self.content = content()
    }
    public var body: Never { fatalError("HStack is primitive") }
    fileprivate func node(_ budget: Int) -> Node { .stack(false, spacing ?? 8, alignment.kind, resolve(content, budget)) }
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
    public func padding(_ length: Double = 12) -> some View { Padding(content: self, amount: length) }
}

public struct LocalizedStringKey: ExpressibleByStringLiteral, Sendable {
    fileprivate let key: String
    public init(_ key: String) { self.key = key }
    public init(stringLiteral value: String) { key = value }
}
public struct Text: View, Primitive {
    fileprivate let text: String
    fileprivate let styles: [NativeTextStyle]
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
    fileprivate func node(_ budget: Int) -> Node { .label(text, styles) }
}
public struct Button<Label: View>: View, Primitive {
    let label: Label
    let action: () -> Void
    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action; self.label = label()
    }
    public var body: Never { fatalError("Button is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        .button(resolve(label, budget).caption, action)
    }
}
extension Button where Label == Text {
    public init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(action: action) { Text(verbatim: title.key) }
    }
}

public struct TextField<Label: View>: View, Primitive {
    private let label: Label
    private let text: Binding<String>
    public init(text: Binding<String>, @ViewBuilder label: () -> Label) {
        self.text = text; self.label = label()
    }
    public var body: Never { fatalError("TextField is primitive") }
    fileprivate func node(_ budget: Int) -> Node {
        .field(resolve(label, budget).caption, text)
    }
}
extension TextField where Label == Text {
    public init(_ title: LocalizedStringKey, text: Binding<String>) {
        self.init(text: text) { Text(verbatim: title.key) }
    }
}
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View, Primitive {
    public var data: Data
    public var content: (Data.Element) -> Content
    private let id: KeyPath<Data.Element, ID>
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
public struct Binding<Value> {
    private let getValue: () -> Value
    private let setValue: (Value) -> Void
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        getValue = get; setValue = set
    }
    public var wrappedValue: Value {
        get { getValue() }
        nonmutating set { setValue(newValue) }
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

@MainActor private class StateStorage {
    var observers: [ObjectIdentifier: () -> Void] = [:]
    func access() { RenderWatch.current?(self) }
    func changed() { for action in Array(observers.values) { action() } }
}
@MainActor private final class StateValue<T>: StateStorage {
    var value: T
    init(_ value: T) { self.value = value }
}
@MainActor private enum RenderWatch {
    static var current: ((StateStorage) -> Void)?
}
@MainActor @propertyWrapper public struct State<Value> {
    private let storage: StateValue<Value>
    public init(wrappedValue value: Value) { storage = StateValue(value) }
    public var wrappedValue: Value {
        get { storage.access(); return storage.value }
        nonmutating set { storage.value = newValue; storage.changed() }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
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
        case .label(let text, _): text
        case .inset(_, let child), .stack(_, _, _, let child): child.caption
        case .group(let nodes): nodes.lazy.map(\.caption).filter { !$0.isEmpty }.joined(separator: " ")
        default: ""
        }
    }
    var spacer: Double? {
        if case .spacer(let value) = self { return valid(value) }
        return nil
    }
}

private func valid(_ d: Double) -> Double { d.isFinite ? max(0, d) : 0 }
private struct Rect {
    var x, y, w, h: Double
    func inset(_ by: Double) -> Rect {
        let a = min(valid(by), min(w, h) / 2)
        return Rect(x: x+a, y: y+a, w: w-2*a, h: h-2*a)
    }
}
private struct Leaf {
    let kind: Int32
    let text: String
    let rect: Rect
    let alignment: Int32
    let event: ((String?) -> Void)?
    var styles: [NativeTextStyle] = []
    var platform: AppKitViewPlan?
}
@MainActor private func layout(_ node: Node, _ box: Rect, _ alignment: Int32, _ output: inout [Leaf]) {
    guard output.count < 4096 else { return }
    switch node {
    case .empty, .spacer: return
    case .inset(let padding, let child): layout(child, box.inset(padding), alignment, &output)
    case .group: layout(.stack(true, 0, alignment, node), box, alignment, &output)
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
            layout(child, region, vertical ? align : alignment, &output)
            cursor += size + gap
        }
    case .label(let label, let styles):
        output.append(Leaf(kind: 1, text: label, rect: box, alignment: alignment, event: nil, styles: styles))
    case .platform(let plan):
        output.append(Leaf(kind:4,text:"",rect:box,alignment:alignment,event:nil,platform:plan))
    case .button(let label, let action):
        output.append(Leaf(kind: 2, text: label, rect: box, alignment: alignment, event: { _ in action() }))
    case .field(_, let binding):
        output.append(Leaf(kind: 3, text: binding.wrappedValue, rect: box, alignment: alignment, event: { if let value = $0 { binding.wrappedValue = value } }))
    }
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
    private let width, height: Int32
    private var leaves: [Leaf] = []
    private var mounted: [Int:(ObjectIdentifier,any MountedAppKitView)] = [:]
    private var observations: [StateStorage] = []
    private var phase = false
    private var dirty = false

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

    // Disconnect event delivery before scheduling native view disposal on the main actor.
    public func close() {
        let id = ObjectIdentifier(self)
        for state in observations { state.observers.removeValue(forKey: id) }
        observations.removeAll()
        for item in mounted.values {item.1.dismantle()}
        mounted.removeAll()
        leaves.removeAll()
        owner?.relay.takeUnretainedValue().receiver = nil
        owner = nil
    }

    public func run() { if let handle { pdui_run(handle) } }
    public var isVisible: Bool { handle.map { pdui_is_visible($0) == 1 } ?? false }

    fileprivate func event(_ index: Int32, _ value: String?) {
        guard !phase, leaves.indices.contains(Int(index)), let event = leaves[Int(index)].event else { return }
        phase = true
        event(value)
        phase = false
        invalidate()
    }

    private func invalidate() {
        guard handle != nil else { return }
        dirty = true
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
        var next: [Leaf] = []
        layout(resolve(rootView, 128), Rect(x: 0, y: 0, w: Double(width), h: Double(height)).inset(12), 0, &next)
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
                pdui_attach_native_view(handle,Int32(i),address,f.x,f.y,f.w,f.h)
                plan.update(instance)
                continue
            }
            leaf.text.withCString { pdui_leaf(handle, Int32(i), leaf.kind, $0, f.x, f.y, f.w, f.h, leaf.alignment) }
            if leaf.kind == 1 {
                let rows=leaf.styles.map {
                    PDLabelSpan(location: $0.location, length: $0.length, red: $0.red, green: $0.green,
                                blue: $0.blue, alpha: $0.alpha, fontSize: $0.fontSize, flags: $0.flags)
                }
                rows.withUnsafeBufferPointer { pdui_apply_label_styles(handle, Int32(i), $0.baseAddress, $0.count) }
            }
        }
        pdui_end(handle)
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

}
