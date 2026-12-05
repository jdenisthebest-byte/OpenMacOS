@_exported import CPDCoreGraphics

extension CGSize: @retroactive Equatable, @retroactive Codable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.height == rhs.height
    }
    public init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        self.init(width: try c.decode(Double.self), height: try c.decode(Double.self))
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(width)
        try c.encode(height)
    }
}
extension CGRect: @retroactive Codable {
    public init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var position = try c.nestedUnkeyedContainer()
        let origin = CGPoint(x: try position.decode(Double.self), y: try position.decode(Double.self))
        self.init(origin: origin, size: try c.decode(CGSize.self))
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.unkeyedContainer()
        var p = c.nestedUnkeyedContainer()
        try p.encode(origin.x)
        try p.encode(origin.y)
        try c.encode(size)
    }
}
extension CGColor {
    public static var clear: CGColor { CGColorCreateGenericRGB(0, 0, 0, 0).takeRetainedValue() }
}
extension CGContext {
    public func draw(_ image: CGImage, in rect: CGRect, byTiling: Bool = false) {
        if !byTiling { CGContextDrawImage(self, rect, image); return }
        let clip = CGContextGetClipBoundingBox(self)
        let w: Double = rect.size.width.native, h: Double = rect.size.height.native
        let x0: Double = rect.origin.x.native, y0: Double = rect.origin.y.native
        let minX: Double = clip.origin.x.native, minY: Double = clip.origin.y.native
        let clipWidth: Double = clip.size.width.native, clipHeight: Double = clip.size.height.native
        guard w.isFinite, h.isFinite, w > 0, h > 0,
              clipWidth > 0, clipHeight > 0 else { return }
        let ix = ((minX - x0) / w).rounded(.down)
        let iy = ((minY - y0) / h).rounded(.down)
        let cols = ((minX + clipWidth - x0) / w).rounded(.up) - ix
        let rows = ((minY + clipHeight - y0) / h).rounded(.up) - iy
        guard ix.isFinite, iy.isFinite, (1...65536).contains(cols), (1...65536).contains(rows), cols * rows <= 65536 else { return }
        for row in 0..<Int(rows) {
            for col in 0..<Int(cols) {
                let x = x0 + (ix + Double(col)) * w
                let y = y0 + (iy + Double(row)) * h
                CGContextDrawImage(self, CGRect(origin: CGPoint(x: CGFloat(x),y: CGFloat(y)), size: rect.size), image)
            }
        }
    }
}

/// The Core Graphics scalar is represented by a single IEEE-754 Double on Intel.
@frozen public struct CGFloat: Sendable,Hashable,Comparable,Codable,
                               ExpressibleByIntegerLiteral,ExpressibleByFloatLiteral {
    public typealias NativeType=Double
    public var native:Double
    public init(_ value:Double){native=value}
    public init(_ value:Int){native=Double(value)}
    public init(integerLiteral value:Int){native=Double(value)}
    public init(floatLiteral value:Double){native=value}
    public static var zero:Self {.init(0.0)}
    public static func < (lhs:Self,rhs:Self)->Bool {lhs.native.isLess(than: rhs.native)}
    public init(from decoder:any Decoder)throws {
        native = try decoder.singleValueContainer().decode(Double.self)
    }
    public func encode(to encoder:any Encoder)throws {
        var value=encoder.singleValueContainer()
        try value.encode(native)
    }
}
