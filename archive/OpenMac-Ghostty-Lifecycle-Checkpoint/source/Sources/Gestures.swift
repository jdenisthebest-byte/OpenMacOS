public import CoreGraphics
import Foundation
import PackedAppKit

public enum CoordinateSpace: Hashable, @unchecked Sendable {
    case global
    case local
    case named(AnyHashable)
}
public struct GestureMask: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let gesture = Self(rawValue: 1)
    public static let subviews = Self(rawValue: 2)
    public static let none: Self = []
    public static let all: Self = [.gesture, .subviews]
}
@MainActor public protocol Gesture {
    associatedtype Value
    associatedtype Body: Gesture
    var body: Body { get }
}
extension Never: Gesture {
    public typealias Value = Never
}
public struct _ChangedGesture<Base: Gesture>: Gesture {
    public typealias Value = Base.Value
    let base: Base
    let action: (Base.Value) -> Void
    public var body: Never { fatalError("Changed gestures are primitive") }
}
public struct _EndedGesture<Base: Gesture>: Gesture {
    public typealias Value = Base.Value
    let base: Base
    let action: (Base.Value) -> Void
    public var body: Never { fatalError("Ended gestures are primitive") }
}
public extension Gesture {
    func onEnded(_ action: @escaping (Value) -> Void) -> _EndedGesture<Self> {
        _EndedGesture(base: self, action: action)
    }
}
public extension Gesture where Value: Equatable {
    func onChanged(_ action: @escaping (Value) -> Void) -> _ChangedGesture<Self> {
        _ChangedGesture(base: self, action: action)
    }
}
public struct DragGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public let time: Date
        public let startLocation: CGPoint
        public let location: CGPoint
        public var translation: CGSize {
            CGSize(width: CGFloat(location.x.native - startLocation.x.native),
                   height: CGFloat(location.y.native - startLocation.y.native))
        }
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.time == rhs.time &&
            lhs.startLocation.x == rhs.startLocation.x && lhs.startLocation.y == rhs.startLocation.y &&
            lhs.location.x == rhs.location.x && lhs.location.y == rhs.location.y
        }
    }
    let minimumDistance: CGFloat
    let coordinateSpace: CoordinateSpace
    public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) {
        self.minimumDistance = minimumDistance
        self.coordinateSpace = coordinateSpace
    }
    public var body: Never { fatalError("Drag gestures are primitive") }
}

@MainActor private struct PointerDrag {
    var threshold: Double
    var global: Bool
    var changed: [(DragGesture.Value) -> Void] = []
    var ended: [(DragGesture.Value) -> Void] = []
}
@MainActor private protocol DragSource { func pointerDrag() -> PointerDrag? }
extension DragGesture: DragSource {
    fileprivate func pointerDrag() -> PointerDrag? {
        PointerDrag(threshold: max(0, minimumDistance.native), global: coordinateSpace == .global)
    }
}
extension _ChangedGesture: DragSource {
    fileprivate func pointerDrag() -> PointerDrag? {
        guard var result = (base as? any DragSource)?.pointerDrag() else { return nil }
        result.changed.append { value in if let value = value as? Base.Value { action(value) } }
        return result
    }
}
extension _EndedGesture: DragSource {
    fileprivate func pointerDrag() -> PointerDrag? {
        guard var result = (base as? any DragSource)?.pointerDrag() else { return nil }
        result.ended.append { value in if let value = value as? Base.Value { action(value) } }
        return result
    }
}

@MainActor private final class DragActionState {
    var drag: PointerDrag?
}
@MainActor private final class DragCoordinator<Content: View> {
    let content: NSHostingView<Content>
    let state = DragActionState()
    init(_ content: Content) { self.content = NSHostingView(rootView: content) }
}

@MainActor private struct GestureHost<Content: View, Action: Gesture>: NSViewRepresentable {
    let content: Content
    let action: Action
    let mask: GestureMask
    func makeCoordinator() -> DragCoordinator<Content> { DragCoordinator(content) }
    func makeNSView(context: Context) -> NSView { pd_sui_drag_new() }
    func updateNSView(_ view: NSView, context: Context) {
        let coordinator = context.coordinator
        coordinator.content.rootView = content
        pd_sui_drag_attach(view, coordinator.content)
        coordinator.state.drag = mask.contains(.gesture) ? (action as? any DragSource)?.pointerDrag() : nil
        guard let drag = coordinator.state.drag else {
            pd_sui_drag_configure(view, 0, 0, nil, nil)
            return
        }
        pd_sui_drag_configure(view, drag.threshold, drag.global ? 1 : 0, Unmanaged.passUnretained(coordinator.state).toOpaque(),
            { raw, phase, x0, y0, x, y in
                MainActor.assumeIsolated {
                    let state = Unmanaged<DragActionState>.fromOpaque(raw).takeUnretainedValue()
                    guard let drag = state.drag else { return }
                    let value = DragGesture.Value(time: Date(), startLocation: CGPoint(x: CGFloat(x0), y: CGFloat(y0)),
                                                   location: CGPoint(x: CGFloat(x), y: CGFloat(y)))
                    for action in phase == 0 ? drag.changed : drag.ended { action(value) }
                }
            })
    }
    static func dismantleNSView(_ view: NSView, coordinator: DragCoordinator<Content>) {
        pd_sui_drag_configure(view, 0, 0, nil, nil)
    }
}
public extension View {
    func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View {
        GestureHost(content: self, action: gesture, mask: mask)
    }
}
