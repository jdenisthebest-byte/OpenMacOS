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
        let w = rect.size.width, h = rect.size.height
        guard w.isFinite, h.isFinite, w > 0, h > 0,
              clip.size.width > 0, clip.size.height > 0 else { return }
        let ix = ((clip.origin.x - rect.origin.x) / w).rounded(.down)
        let iy = ((clip.origin.y - rect.origin.y) / h).rounded(.down)
        let cols = ((clip.origin.x + clip.size.width - rect.origin.x) / w).rounded(.up) - ix
        let rows = ((clip.origin.y + clip.size.height - rect.origin.y) / h).rounded(.up) - iy
        guard ix.isFinite, iy.isFinite, (1...65536).contains(cols), (1...65536).contains(rows), cols * rows <= 65536 else { return }
        for row in 0..<Int(rows) {
            for col in 0..<Int(cols) {
                let x = rect.origin.x + (ix + Double(col)) * w
                let y = rect.origin.y + (iy + Double(row)) * h
                CGContextDrawImage(self, CGRect(origin: CGPoint(x: x,y: y), size: rect.size), image)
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
    public static func < (lhs:Self,rhs:Self)->Bool {lhs.native<rhs.native}
    public init(from decoder:any Decoder)throws {
        native = try decoder.singleValueContainer().decode(Double.self)
    }
    public func encode(to encoder:any Encoder)throws {
        var value=encoder.singleValueContainer()
        try value.encode(native)
    }
}
