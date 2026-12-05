public import Foundation
public import CoreGraphics
public import PackedAppKit

@frozen public struct Color: Hashable, Sendable {
    let channels: [Double]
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

@frozen public struct Font:Hashable,Sendable {
    public enum Design:Hashable,Sendable {case `default`,serif,rounded,monospaced}
    public enum TextStyle:Hashable,Sendable {
        case largeTitle,title,title2,title3,headline,subheadline,body,callout,footnote,caption,caption2
    }
    @frozen public struct Weight:Hashable,Sendable {
        public let value:Double
        public init(_ value:Double){self.value=value}
        public static var ultraLight:Self {.init(-0.8)}
        public static var thin:Self {.init(-0.6)}
        public static var light:Self {.init(-0.4)}
        public static var regular:Self {.init(0)}
        public static var medium:Self {.init(0.23)}
        public static var semibold:Self {.init(0.3)}
        public static var bold:Self {.init(0.4)}
        public static var heavy:Self {.init(0.56)}
        public static var black:Self {.init(0.62)}
    }
    @usableFromInline final class Spec:Sendable {
        let size:Double
        let design:Design
        let weight:Weight
        let tabular:Bool
        init(size:Double,design:Design,weight:Weight,tabular:Bool) {
            self.size=size;self.design=design;self.weight=weight;self.tabular=tabular
        }
    }
    private let spec:Spec
    fileprivate var pointSize:Double {spec.size}
    fileprivate var design:Design {spec.design}
    fileprivate var emphasis:Weight {spec.weight}
    fileprivate var tabularDigits:Bool {spec.tabular}
    public static func == (lhs:Self,rhs:Self)->Bool {
        lhs.pointSize==rhs.pointSize && lhs.design==rhs.design && lhs.emphasis==rhs.emphasis && lhs.tabularDigits==rhs.tabularDigits
    }
    public func hash(into hasher:inout Hasher) {
        hasher.combine(pointSize);hasher.combine(design);hasher.combine(emphasis);hasher.combine(tabularDigits)
    }
    private init(size:Double,weight:Weight = .regular,design:Design = .default,tabular:Bool=false) {
        spec=Spec(size:size.isFinite ? max(1,min(512,size)) : 13,design:design,weight:weight,tabular:tabular)
    }
    public static var body:Self {.init(size:13)}
    public static var caption:Self {.init(size:11)}
    public static var caption2:Self {.init(size:10)}
    public static var title:Self {.init(size:24)}
    public static var headline:Self {.init(size:13,weight:.semibold)}
    public static var subheadline:Self {.init(size:12)}
    public static var callout:Self {.init(size:12)}
    public static func system(size:Double)->Self {.init(size:size)}
    public static func system(size:CoreGraphics.CGFloat,weight:Weight?=nil,design:Design?=nil)->Self {
        .init(size:size.native,weight:weight ?? .regular,design:design ?? .default)
    }
    public static func system(_ style:TextStyle,design:Design?=nil,weight:Weight?=nil)->Self {
        let sizes:[TextStyle:Double]=[.largeTitle:29,.title:24,.title2:21,.title3:18,.headline:13,
            .subheadline:12,.body:13,.callout:12,.footnote:11,.caption:11,.caption2:10]
        return .init(size:sizes[style] ?? 13,weight:weight ?? (style == .headline ? .semibold : .regular),
            design:design ?? .default)
    }
    public func weight(_ value:Weight)->Self {.init(size:pointSize,weight:value,design:design,tabular:tabularDigits)}
    public func bold()->Self {weight(.bold)}
    public func monospaced()->Self {.init(size:pointSize,weight:emphasis,design:.monospaced,tabular:true)}
    func tabular()->Self {.init(size:pointSize,weight:emphasis,design:design,tabular:true)}
    public init(_ font:PackedAppKit.CTFont) {
        self.init(size:CTFontGetSize(font).native)
    }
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
    var flags:UInt32 {
        var flags:UInt32=(color != nil ? 1 : 0)|(font != nil ? 2 : 0)
        guard let font else {return flags}
        if font.emphasis.value>=0.28 {flags|=4}
        if font.design == .monospaced {flags|=8}
        if font.tabularDigits {flags|=16}
        if font.design == .rounded {flags|=32}
        if font.design == .serif {flags|=64}
        let weight=font.emphasis.value.isFinite ? UInt32(((max(-1,min(1,font.emphasis.value))+1)*100).rounded()) : 100
        return flags | (weight<<8)
    }
}
