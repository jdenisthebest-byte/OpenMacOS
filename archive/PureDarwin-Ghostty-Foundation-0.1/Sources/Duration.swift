import CPDFormatting

public struct Locale: Codable, Hashable, Sendable {
    public let identifier: String
    public init(identifier: String) { self.identifier = identifier }
    public static var current: Locale { .init(identifier: String(cString: pd_locale_id())) }
    public func _bridgeToObjectiveC() -> NSLocale { identifier.withCString { pd_make_locale($0) } }
}

public protocol FormatStyle: Codable, Hashable {
    associatedtype FormatInput
    associatedtype FormatOutput
    func format(_ value: FormatInput) -> FormatOutput
    func locale(_ locale: Locale) -> Self
}
extension FormatStyle { public func locale(_ locale: Locale) -> Self { self } }

extension Swift.Duration {
    public struct UnitsFormatStyle: FormatStyle, Sendable {
        public struct Unit: Codable, Hashable, Sendable {
            private enum Name: Int, Codable, CaseIterable, Sendable {
                case weeks, days, hours, minutes, seconds, milliseconds, microseconds, nanoseconds
            }
            private let name: Name
            private init(_ name: Name) { self.name = name }
            public static var weeks: Self { .init(.weeks) }
            public static var days: Self { .init(.days) }
            public static var hours: Self { .init(.hours) }
            public static var minutes: Self { .init(.minutes) }
            public static var seconds: Self { .init(.seconds) }
            public static var milliseconds: Self { .init(.milliseconds) }
            public static var microseconds: Self { .init(.microseconds) }
            public static var nanoseconds: Self { .init(.nanoseconds) }
            fileprivate var rank: Int { name.rawValue }
            fileprivate var factor: Double { [604800,86400,3600,60,1,0.001,0.000001,0.000000001][rank] }
            fileprivate var icu: String { ["week","day","hour","minute","second","millisecond","microsecond","nanosecond"][rank] }
            fileprivate var suffix: String { ["w","d","h","m","s","ms","μs","ns"][rank] }
        }
        public struct UnitWidth: Codable, Hashable, Sendable {
            fileprivate let style: Int32
            public static var wide: Self { .init(style: 0) }
            public static var abbreviated: Self { .init(style: 1) }
            public static var condensedAbbreviated: Self { .init(style: 2) }
            public static var narrow: Self { .init(style: 2) }
            fileprivate var skeleton: String {
                style == 0 ? "unit-width-full-name" : style == 1 ? "unit-width-short" : "unit-width-narrow"
            }
        }
        public struct ZeroValueUnitsDisplayStrategy: Codable, Hashable, Sendable {
            fileprivate let length: Int
            public static var hide: Self { .init(length: 0) }
            public static func show(length: Int) -> Self { .init(length: Swift.max(1,length)) }
        }
        public struct FractionalPartDisplayStrategy: Codable, Hashable, Sendable {
            public var minimumLength: Int
            public var maximumLength: Int
            private var roundingCode: UInt8 = 0
            public var roundingRule: FloatingPointRoundingRule {
                get {
                    switch roundingCode {
                    case 1: return .toNearestOrAwayFromZero
                    case 2: return .up
                    case 3: return .down
                    case 4: return .towardZero
                    case 5: return .awayFromZero
                    default: return .toNearestOrEven
                    }
                }
                set {
                    switch newValue {
                    case .toNearestOrAwayFromZero: roundingCode=1
                    case .up: roundingCode=2
                    case .down: roundingCode=3
                    case .towardZero: roundingCode=4
                    case .awayFromZero: roundingCode=5
                    default: roundingCode=0
                    }
                }
            }
            public var roundingIncrement: Double?
            public init<R: RangeExpression>(lengthLimits: R, roundingRule: FloatingPointRoundingRule = .toNearestOrEven,
                                            roundingIncrement: Double? = nil) where R.Bound == Int {
                let range=lengthLimits.relative(to: 0..<10)
                minimumLength=Swift.min(9,Swift.max(0,range.lowerBound))
                maximumLength=Swift.min(9,Swift.max(minimumLength,range.upperBound == Int.min ? Int.min : range.upperBound-1))
                self.roundingRule=roundingRule
                self.roundingIncrement=roundingIncrement
            }
            public static var hide: Self { hide() }
            public static func hide(rounded rule: FloatingPointRoundingRule = .toNearestOrEven) -> Self {
                .init(lengthLimits: 0...0, roundingRule: rule)
            }
            public static func show(length: Int, rounded rule: FloatingPointRoundingRule = .toNearestOrEven, increment: Double? = nil) -> Self {
                .init(lengthLimits: Swift.min(9,Swift.max(0,length))...Swift.min(9,Swift.max(0,length)),roundingRule:rule,roundingIncrement:increment)
            }
        }

        public var locale: Locale = .current
        public var allowedUnits: Set<Unit>
        public var unitWidth: UnitWidth
        public var maximumUnitCount: Int?
        public var zeroValueUnitsDisplay: ZeroValueUnitsDisplayStrategy
        public var fractionalPartDisplay: FractionalPartDisplayStrategy
        public var valueLengthLimits: Range<Int>?

        public init(allowedUnits: Set<Unit>, width: UnitWidth, maximumUnitCount: Int? = nil,
                    zeroValueUnits: ZeroValueUnitsDisplayStrategy = .hide, valueLength: Int? = nil,
                    fractionalPart: FractionalPartDisplayStrategy = .hide) {
            self.allowedUnits=allowedUnits
            self.unitWidth=width
            self.maximumUnitCount=maximumUnitCount
            self.zeroValueUnitsDisplay=zeroValueUnits
            self.fractionalPartDisplay=fractionalPart
            self.valueLengthLimits=valueLength.map { Swift.max(1,Swift.min(24,$0))..<25 }
        }
        public func locale(_ locale: Locale) -> Self {
            var copy=self; copy.locale=locale; return copy
        }
        public func format(_ value: Swift.Duration) -> String {
            let all=allowedUnits.sorted { $0.rank < $1.rank }
            guard !all.isEmpty else { return "" }
            let c=value.components
            let amount=Double(c.seconds) + Double(c.attoseconds) / 1e18
            let negative=amount<0
            let start = zeroValueUnitsDisplay.length>0 ? 0 : (all.firstIndex { abs(amount)>=$0.factor } ?? all.count-1)
            let units=Array(all.dropFirst(start).prefix(Swift.max(1,maximumUnitCount ?? all.count)))
            let low=units[units.count-1].factor
            let digits = Swift.max(0,Swift.min(9,fractionalPartDisplay.maximumLength))
            var scale=1.0
            for _ in 0..<digits { scale*=10 }
            let rawStep=fractionalPartDisplay.roundingIncrement ?? 1/scale
            let step=rawStep.isFinite && rawStep>0 ? rawStep : 1/scale
            let scaled=amount/low/step
            var remaining=scaled.isFinite ? abs(scaled.rounded(fractionalPartDisplay.roundingRule)*step*low) : abs(amount)
            var parts:[[UInt16]]=[]
            for (i,u) in units.enumerated() {
                let last=i==units.count-1
                var number=remaining/u.factor
                if !last { number=number.rounded(.down); remaining=Swift.max(0,remaining-number*u.factor) }
                if number==0 && zeroValueUnitsDisplay.length==0 && (!last || !parts.isEmpty) { continue }
                if parts.isEmpty && negative && number != 0 { number = -number }
                let minimum = last ? Swift.max(0,Swift.min(digits,fractionalPartDisplay.minimumLength)) : 0
                let fraction=last ? digits : 0
                let precision=fraction==0 ? "precision-integer" : "." + String(repeating:"0",count:minimum) + String(repeating:"#",count:fraction-minimum)
                let requestedPad=Swift.max(1,Swift.min(24,Swift.max(valueLengthLimits?.lowerBound ?? 1,zeroValueUnitsDisplay.length)))
                let pad="integer-width/+" + String(repeating:"0", count:requestedPad)
                let skeleton=Array("measure-unit/duration-\(u.icu) \(unitWidth.skeleton) \(precision) \(pad) group-off".utf16)
                var out=[UInt16](repeating:0,count:256)
                let n=locale.identifier.withCString { id in
                    skeleton.withUnsafeBufferPointer { s in
                        out.withUnsafeMutableBufferPointer { o in pd_unit_format(id,s.baseAddress!,Int32(s.count),number,o.baseAddress!,Int32(o.count)) }
                    }
                }
                parts.append(n>=0 ? Array(out.prefix(Int(n))) : Array("\(number) \(u.suffix)".utf16))
            }
            guard !parts.isEmpty else { return "" }
            let lens=parts.map { Int32($0.count) }
            let flat=parts.flatMap { $0 }
            var output=[UInt16](repeating:0,count:2048)
            let n=locale.identifier.withCString { id in
                flat.withUnsafeBufferPointer { f in
                    lens.withUnsafeBufferPointer { l in
                        output.withUnsafeMutableBufferPointer { o in pd_list_format(id,unitWidth.style,f.baseAddress!,l.baseAddress!,Int32(l.count),o.baseAddress!,Int32(o.count)) }
                    }
                }
            }
            if n>=0 { return String(decoding:output.prefix(Int(n)),as:UTF16.self) }
            return parts.map { String(decoding:$0,as:UTF16.self) }.joined(separator:" ")
        }
    }

    public func formatted<S: FormatStyle>(_ style: S) -> S.FormatOutput where S.FormatInput==Self { style.format(self) }
}

extension FormatStyle where Self==Swift.Duration.UnitsFormatStyle {
    public static func units(allowed units: Set<Swift.Duration.UnitsFormatStyle.Unit> = [.hours,.minutes,.seconds],
                             width: Swift.Duration.UnitsFormatStyle.UnitWidth = .abbreviated,
                             maximumUnitCount: Int? = nil, zeroValueUnits: Swift.Duration.UnitsFormatStyle.ZeroValueUnitsDisplayStrategy = .hide,
                             valueLength: Int? = nil, fractionalPart: Swift.Duration.UnitsFormatStyle.FractionalPartDisplayStrategy = .hide) -> Self {
        .init(allowedUnits:units,width:width,maximumUnitCount:maximumUnitCount,zeroValueUnits:zeroValueUnits,
              valueLength:valueLength,fractionalPart:fractionalPart)
    }
}
