import CPDFormatting

extension Date {
    public struct FormatStyle: Sendable, Hashable {
        public struct DateStyle: Sendable, Hashable {
            fileprivate let code: Int32
            public static var omitted: Self { .init(code: -1) }
            public static var numeric: Self { .init(code: 3) }
            public static var abbreviated: Self { .init(code: 2) }
            public static var long: Self { .init(code: 1) }
            public static var complete: Self { .init(code: 0) }
        }
        public struct TimeStyle: Sendable, Hashable {
            fileprivate let code: Int32
            public static var omitted: Self { .init(code: -1) }
            public static var shortened: Self { .init(code: 3) }
            public static var standard: Self { .init(code: 2) }
            public static var complete: Self { .init(code: 0) }
        }
    }
    public func formatted(date: FormatStyle.DateStyle, time: FormatStyle.TimeStyle) -> String {
        if date.code == -1 && time.code == -1 { return "" }
        guard timeIntervalSince1970.isFinite else { return "" }
        return withUnsafeTemporaryAllocation(of: UInt16.self, capacity: 512) { buf in
            let n = pd_date_format(pd_locale_id(),date.code,time.code,timeIntervalSince1970,buf.baseAddress!,Int32(buf.count))
            guard n >= 0 else { return description }
            return String(decoding:buf.prefix(Int(n)),as:UTF16.self)
        }
    }
}
