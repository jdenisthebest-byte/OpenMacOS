public import CoreGraphics
import PackedAppKit

public protocol VectorArithmetic: AdditiveArithmetic {
    mutating func scale(by rhs: Double)
    var magnitudeSquared: Double { get }
}

public struct EmptyAnimatableData: VectorArithmetic, Sendable {
    public init() {}
    public static var zero: Self { .init() }
    public static func + (_ lhs: Self, _ rhs: Self) -> Self { .zero }
    public static func - (_ lhs: Self, _ rhs: Self) -> Self { .zero }
    public mutating func scale(by rhs: Double) {}
    public var magnitudeSquared: Double { 0 }
}

public protocol Animatable {
    associatedtype AnimatableData: VectorArithmetic = EmptyAnimatableData
    var animatableData: AnimatableData { get set }
}
public extension Animatable where AnimatableData == EmptyAnimatableData {
    var animatableData: EmptyAnimatableData {
        get { .init() }
        set {}
    }
}

public struct FillStyle: Equatable, Sendable {
    public var isEOFilled: Bool
    public var isAntialiased: Bool
    public init(eoFill: Bool = false, antialiased: Bool = true) {
        isEOFilled = eoFill
        isAntialiased = antialiased
    }
}

public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat
    public var lineCap: CGLineCap
    public var lineJoin: CGLineJoin
    public var miterLimit: CGFloat
    public var dash: [CGFloat]
    public var dashPhase: CGFloat

    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = CGLineCap(rawValue: 0),
                lineJoin: CGLineJoin = CGLineJoin(rawValue: 0), miterLimit: CGFloat = 10,
                dash: [CGFloat] = [], dashPhase: CGFloat = 0) {
        self.lineWidth = lineWidth
        self.lineCap = lineCap
        self.lineJoin = lineJoin
        self.miterLimit = miterLimit
        self.dash = dash
        self.dashPhase = dashPhase
    }
}

public struct Path {
    var pieces: [PDSUIPathElement] = []
    var strokeStyle: StrokeStyle?
    public init() {}
    public init(_ draw: (inout Path) -> Void) { draw(&self) }

    public mutating func move(to point: CGPoint) { add(0, point.x.native, point.y.native) }
    public mutating func addLine(to point: CGPoint) { add(1, point.x.native, point.y.native) }
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {
        pieces.append(PDSUIPathElement(kind: 2, x: end.x.native, y: end.y.native,
            cx1: control1.x.native, cy1: control1.y.native, cx2: control2.x.native, cy2: control2.y.native))
    }
    public mutating func closeSubpath() { add(3, 0, 0) }

    mutating func add(_ kind: Int32, _ x: Double, _ y: Double) {
        pieces.append(PDSUIPathElement(kind: kind, x: x, y: y, cx1: 0, cy1: 0, cx2: 0, cy2: 0))
    }

    public init(_ rect: CGRect) {
        self.init(rect: rect, radii: .init())
    }

    init(rect: CGRect, radii: RectangleCornerRadii) {
        let x = rect.origin.x.native, y = rect.origin.y.native
        let w = Swift.max(0, rect.size.width.native), h = Swift.max(0, rect.size.height.native)
        let maxRadius = Swift.min(w, h) * 0.5
        let r = [radii.topLeft, radii.topRight, radii.bottomRight, radii.bottomLeft]
            .map { Swift.max(0, Swift.min(maxRadius, $0.native)) }
        let corners = [(x + w, y), (x + w, y + h), (x, y + h), (x, y)]
        add(0, x + r[0], y)
        for (index, (cx, cy)) in corners.enumerated() {
            let radius = r[(index + 1) % 4]
            let angle = -Double.pi / 2 + Double(index) * Double.pi / 2
            let centerX = cx + (index < 2 ? -radius : radius)
            let centerY = cy + (index == 0 || index == 3 ? radius : -radius)
            for sample in 0...12 {
                let a = angle + Double(sample) * Double.pi / 24
                add(1, centerX + radius * pd_sui_cos(a), centerY + radius * pd_sui_sin(a))
            }
        }
        closeSubpath()
    }

    public init(ellipseIn rect: CGRect) {
        let rx = Swift.max(0, rect.size.width.native * 0.5)
        let ry = Swift.max(0, rect.size.height.native * 0.5)
        let x = rect.origin.x.native + rx
        let y = rect.origin.y.native + ry
        for i in 0..<72 {
            let angle = Double(i) * 2 * Double.pi / 72
            add(i == 0 ? 0 : 1, x + rx * pd_sui_cos(angle), y + ry * pd_sui_sin(angle))
        }
        closeSubpath()
    }
}

public enum ShapeRole: Sendable { case fill, stroke, separator }
public enum LayoutDirectionBehavior: Sendable { case fixed, mirrors }

@MainActor public protocol Shape: Animatable, View {
    func path(in rect: CGRect) -> Path
    static var role: ShapeRole { get }
    var layoutDirectionBehavior: LayoutDirectionBehavior { get }
    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize
}

public struct ProposedViewSize: Sendable {
    public var width: CGFloat?
    public var height: CGFloat?
    public init(width: CGFloat?, height: CGFloat?) {
        self.width = width
        self.height = height
    }
}
public extension Shape {
    static var role: ShapeRole { .fill }
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
    var body: _ShapeView<Self, ForegroundStyle> { fill(ForegroundStyle()) }
    func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> _ShapeView<Self, S> {
        _ShapeView(shape: self, style: content, fillStyle: style)
    }
    func stroke(style: StrokeStyle) -> _StrokedShape<Self> { _StrokedShape(shape: self, style: style) }
    func stroke(lineWidth: CGFloat = 1) -> _StrokedShape<Self> {
        stroke(style: StrokeStyle(lineWidth: lineWidth))
    }
}

public protocol ShapeStyle: Sendable {
    func resolveColor() -> Color
}
extension Color: ShapeStyle {
    public func resolveColor() -> Color { self }
}
public struct AnyShapeStyle: ShapeStyle {
    private let style: any ShapeStyle
    public init<S: ShapeStyle>(_ style: S) { self.style = style }
    public func resolveColor() -> Color { style.resolveColor() }
}
public struct ForegroundStyle: ShapeStyle {
    public init() {}
    public func resolveColor() -> Color { .black }
}
public struct BackgroundStyle: ShapeStyle {
    public init() {}
    public func resolveColor() -> Color { .white }
}
public struct HierarchicalShapeStyle: ShapeStyle {
    private let level: Double
    public static var primary: Self { Self(level: 1.0) }
    public static var secondary: Self { Self(level: 0.58) }
    public static var tertiary: Self { Self(level: 0.33) }
    public func resolveColor() -> Color { .black.opacity(level) }
}

public struct _ShapeView<S: Shape, Style: ShapeStyle>: NSViewRepresentable {
    let shape: S
    let style: Style
    let fillStyle: FillStyle

    public func makeNSView(context: Context) -> NSView { pd_sui_make_shape() }
    public func updateNSView(_ view: NSView, context: Context) {
        var width = 0.0, height = 0.0
        pd_sui_shape_size(view, &width, &height)
        let rect = CGRect(origin: CGPoint(x: 0, y: 0), size: CGSize(width: CGFloat(width), height: CGFloat(height)))
        let shapePath = shape.path(in: rect)
        let color = style.resolveColor().channels
        let stroke = shapePath.strokeStyle
        let dash = stroke?.dash.map(\.native) ?? []
        shapePath.pieces.withUnsafeBufferPointer { pieces in
            dash.withUnsafeBufferPointer { dashes in
                pd_sui_update_shape(view, pieces.baseAddress, pieces.count, color[0], color[1], color[2], color[3],
                    stroke?.lineWidth.native ?? -1, UInt32(bitPattern: stroke?.lineCap.rawValue ?? 0),
                    UInt32(bitPattern: stroke?.lineJoin.rawValue ?? 0),
                    stroke?.miterLimit.native ?? 10, dashes.baseAddress, dashes.count, stroke?.dashPhase.native ?? 0,
                    fillStyle.isEOFilled ? 1 : 0)
            }
        }
    }
}
public struct _StrokedShape<S: Shape>: Shape {
    let shape: S
    let style: StrokeStyle
    public static var role: ShapeRole { .stroke }
    public func path(in rect: CGRect) -> Path {
        var path = shape.path(in: rect)
        path.strokeStyle = style
        return path
    }
}

@MainActor public protocol InsettableShape: Shape {
    associatedtype InsetShape: InsettableShape
    func inset(by amount: CGFloat) -> InsetShape
}

public enum RoundedCornerStyle: Sendable { case circular, continuous }
public struct RectangleCornerRadii: Sendable {
    public var topLeft, topRight, bottomRight, bottomLeft: CGFloat
    public init(topLeft: CGFloat = 0, topRight: CGFloat = 0, bottomRight: CGFloat = 0, bottomLeft: CGFloat = 0) {
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomRight = bottomRight
        self.bottomLeft = bottomLeft
    }
}
func insetRect(_ rect: CGRect, amount: CGFloat) -> CGRect {
    let a = amount.native
    return CGRect(origin: CGPoint(x: CGFloat(rect.origin.x.native + a), y: CGFloat(rect.origin.y.native + a)),
        size: CGSize(width: CGFloat(Swift.max(0, rect.size.width.native - 2 * a)),
                     height: CGFloat(Swift.max(0, rect.size.height.native - 2 * a))))
}

public struct Rectangle: InsettableShape {
    public init() {}
    public func path(in rect: CGRect) -> Path { Path(rect) }
    public func inset(by amount: CGFloat) -> _Inset { _Inset(amount: amount) }
    public struct _Inset: InsettableShape {
        let amount: CGFloat
        public func inset(by amount: CGFloat) -> _Inset { _Inset(amount: CGFloat(self.amount.native + amount.native)) }
        public func path(in rect: CGRect) -> Path { Path(insetRect(rect, amount: amount)) }
    }
}
public struct Circle: InsettableShape {
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let side = Swift.min(rect.size.width.native, rect.size.height.native)
        let origin = CGPoint(x: CGFloat(rect.origin.x.native + (rect.size.width.native - side) * 0.5),
                             y: CGFloat(rect.origin.y.native + (rect.size.height.native - side) * 0.5))
        return Path(ellipseIn: CGRect(origin: origin, size: CGSize(width: CGFloat(side), height: CGFloat(side))))
    }
    public func inset(by amount: CGFloat) -> _Inset { _Inset(amount: amount) }
    public struct _Inset: InsettableShape {
        let amount: CGFloat
        public func inset(by amount: CGFloat) -> _Inset { _Inset(amount: CGFloat(self.amount.native + amount.native)) }
        public func path(in rect: CGRect) -> Path { Circle().path(in: insetRect(rect, amount: amount)) }
    }
}
public struct RoundedRectangle: InsettableShape {
    public let cornerRadius: CGFloat
    public let style: RoundedCornerStyle
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {
        self.cornerRadius = cornerRadius
        self.style = style
    }
    public func path(in rect: CGRect) -> Path {
        Path(rect: rect, radii: .init(topLeft: cornerRadius, topRight: cornerRadius,
            bottomRight: cornerRadius, bottomLeft: cornerRadius))
    }
    public func inset(by amount: CGFloat) -> _Inset { _Inset(shape: self, amount: amount) }
    public struct _Inset: InsettableShape {
        let shape: RoundedRectangle
        let amount: CGFloat
        public func inset(by amount: CGFloat) -> _Inset { _Inset(shape: shape, amount: CGFloat(self.amount.native + amount.native)) }
        public func path(in rect: CGRect) -> Path {
            RoundedRectangle(cornerRadius: CGFloat(Swift.max(0, shape.cornerRadius.native - amount.native)), style: shape.style)
                .path(in: insetRect(rect, amount: amount))
        }
    }
}
public struct Capsule: InsettableShape {
    public let style: RoundedCornerStyle
    public init(style: RoundedCornerStyle = .continuous) { self.style = style }
    public func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: CGFloat(Swift.min(rect.size.width.native, rect.size.height.native) * 0.5),
            style: style).path(in: rect)
    }
    public func inset(by amount: CGFloat) -> _Inset { _Inset(shape: self, amount: amount) }
    public struct _Inset: InsettableShape {
        let shape: Capsule
        let amount: CGFloat
        public func inset(by amount: CGFloat) -> _Inset { _Inset(shape: shape, amount: CGFloat(self.amount.native + amount.native)) }
        public func path(in rect: CGRect) -> Path { shape.path(in: insetRect(rect, amount: amount)) }
    }
}
public struct UnevenRoundedRectangle: Shape {
    public let cornerRadii: RectangleCornerRadii
    public let style: RoundedCornerStyle
    public init(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) {
        self.cornerRadii = cornerRadii
        self.style = style
    }
    public func path(in rect: CGRect) -> Path { Path(rect: rect, radii: cornerRadii) }
}
