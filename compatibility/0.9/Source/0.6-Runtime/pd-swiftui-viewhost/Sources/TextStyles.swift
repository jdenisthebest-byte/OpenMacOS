public import Foundation

public struct Color: Hashable, Sendable {
    fileprivate let channels: [Double]
    public init(red:Double, green:Double, blue:Double, opacity:Double=1) {
        func channel(_ x:Double)->Double { x.isFinite ? max(0,min(1,x)) : 0 }
        channels=[channel(red),channel(green),channel(blue),channel(opacity)]
    }
    public static var black: Self { .init(red:0,green:0,blue:0) }
    public static var white: Self { .init(red:1,green:1,blue:1) }
    public static var red: Self { .init(red:1,green:0,blue:0) }
    public static var blue: Self { .init(red:0,green:0,blue:1) }
    public func opacity(_ value:Double)->Self {
        .init(red:channels[0],green:channels[1],blue:channels[2],opacity:channels[3]*value)
    }
}

public struct Font: Hashable, Sendable {
    fileprivate let pointSize: Double
    fileprivate let isBold: Bool
    private init(size:Double,bold:Bool=false) { pointSize=size;isBold=bold }
    public static var body: Self { .init(size:13) }
    public static var caption: Self { .init(size:11) }
    public static var title: Self { .init(size:24) }
    public static func system(size:Double)->Self {
        .init(size:size.isFinite ? max(1,min(512,size)) : 13)
    }
    public func bold()->Self { .init(size:pointSize,bold:true) }
}

public extension AttributeScopes {
    struct SwiftUIAttributes: AttributeScope {
        public let foregroundColor: ForegroundColorAttribute
        public let font: FontAttribute
        public enum ForegroundColorAttribute: AttributedStringKey {
            public typealias Value=Color
            public static var name:String {"SwiftUI.ForegroundColor"}
        }
        public enum FontAttribute: AttributedStringKey {
            public typealias Value=Font
            public static var name:String {"SwiftUI.Font"}
        }
    }
    var swiftUI:SwiftUIAttributes.Type { SwiftUIAttributes.self }
}

public extension AttributeDynamicLookup {
    subscript<Key:AttributedStringKey>(dynamicMember path:KeyPath<AttributeScopes.SwiftUIAttributes,Key>)->Key {
        self[Key.self]
    }
}

struct NativeTextStyle {
    let location: Int
    let length: Int
    let color: Color?
    let font: Font?
    var red: Double {color?.channels[0] ?? 0}
    var green: Double {color?.channels[1] ?? 0}
    var blue: Double {color?.channels[2] ?? 0}
    var alpha: Double {color?.channels[3] ?? 1}
    var fontSize: Double {font?.pointSize ?? 0}
    var flags: UInt32 {(color != nil ? 1 : 0) | (font != nil ? 2 : 0) | (font?.isBold == true ? 4 : 0)}
}
