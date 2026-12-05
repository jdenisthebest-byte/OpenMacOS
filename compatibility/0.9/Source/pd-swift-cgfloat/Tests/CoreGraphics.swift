import CoreGraphics
@main struct Fixture {
    static func main() {
        let a = CGSize(width: 3, height: 4)
        let b = CGSize(width: 3, height: 4)
        precondition(a == b && a != CGSize(width: 4, height: 3))
        func requiresCodable<T: Codable>(_: T) {}
        requiresCodable(a)
        requiresCodable(CGRect(origin: CGPoint(x: 3, y: 4), size: a))
        precondition(CGColorGetAlpha(CGColor.clear) == 0)
        print("PD_SWIFT_COREGRAPHICS_PASS geometry-equality coding-conformance clear-alpha")
    }
}
