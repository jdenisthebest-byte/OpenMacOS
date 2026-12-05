import PDDispatchC
import Combine

extension OS_dispatch_queue: @retroactive Scheduler {
    public struct SchedulerOptions {
        private let qos: dispatch_qos_class_t
        private let relativePriority: Int32
        private let flags: dispatch_block_flags_t
        fileprivate let group: dispatch_group_t?
        public init(qos: dispatch_qos_class_t = QOS_CLASS_UNSPECIFIED, relativePriority: Int32 = 0,
                    flags: dispatch_block_flags_t = [], group: dispatch_group_t? = nil) {
            self.qos = qos; self.relativePriority = min(0, max(-15, relativePriority))
            self.flags = flags; self.group = group
        }
        fileprivate func wrap(_ action: @escaping () -> Void) -> @convention(block) () -> Void {
            if qos == QOS_CLASS_UNSPECIFIED && flags.rawValue == 0 { return action }
            return dispatch_block_create_with_qos_class(flags, qos, relativePriority, action)
        }
    }
    public struct SchedulerTimeType: Strideable {
        private let time: dispatch_time_t
        public init(rawDispatchTime: UInt64) { time = rawDispatchTime }
        public struct Stride: SchedulerTimeIntervalConvertible, Comparable, SignedNumeric, Hashable {
            public typealias IntegerLiteralType = Int
            public typealias Magnitude = UInt
            fileprivate let ns: Int
            fileprivate init(_ ns: Int) { self.ns = ns }
            public init(integerLiteral value: Int) { self.init(value) }
            public init?<T: BinaryInteger>(exactly source: T) {
                guard let n = Int(exactly: source) else { return nil }; self.init(n)
            }
            public var magnitude: UInt { ns.magnitude }
            public static func < (lhs: Self, rhs: Self) -> Bool { lhs.ns < rhs.ns }
            public static func + (lhs: Self, rhs: Self) -> Self {
                let (n, overflow) = lhs.ns.addingReportingOverflow(rhs.ns)
                return .init(overflow ? (lhs.ns < 0 ? .min : .max) : n)
            }
            public static prefix func - (value: Self) -> Self { .init(value.ns == .min ? .max : -value.ns) }
            public static func - (lhs: Self, rhs: Self) -> Self {
                let (n, overflow) = lhs.ns.subtractingReportingOverflow(rhs.ns)
                return .init(overflow ? (lhs.ns < 0 ? .min : .max) : n)
            }
            public static func * (lhs: Self, rhs: Self) -> Self {
                let (n, overflow) = lhs.ns.multipliedReportingOverflow(by: rhs.ns)
                return .init(overflow ? ((lhs.ns < 0) != (rhs.ns < 0) ? .min : .max) : n)
            }
            public static func *= (lhs: inout Self, rhs: Self) { lhs = lhs * rhs }
            public static func seconds(_ value: Int) -> Self { .init(value) * .init(1_000_000_000) }
            public static func seconds(_ value: Double) -> Self {
                let ns = value * 1_000_000_000
                if ns.isNaN { return .zero }
                if ns >= Double(Int.max) { return .init(.max) }
                if ns <= Double(Int.min) { return .init(.min) }
                return .init(Int(ns))
            }
            public static func milliseconds(_ value: Int) -> Self { .init(value) * .init(1_000_000) }
            public static func microseconds(_ value: Int) -> Self { .init(value) * .init(1_000) }
            public static func nanoseconds(_ value: Int) -> Self { .init(value) }
        }
        public func distance(to other: Self) -> Stride {
            // Dispatch stores its monotonic deadlines in host absolute ticks.
            // Recover nanosecond scale via the Mach timebase.
            var base = mach_timebase_info_data_t()
            mach_timebase_info(&base)
            let diff = other.time >= time ? other.time - time : time - other.time
            let product = diff.multipliedFullWidth(by: UInt64(base.numer))
            let divisor = UInt64(base.denom)
            let scaled = divisor > product.high ? divisor.dividingFullWidth(product).quotient : UInt64.max
            let positive = Int(clamping: scaled)
            return .init(other.time >= time ? positive : -positive)
        }
        public func advanced(by stride: Stride) -> Self {
            .init(rawDispatchTime: dispatch_time(time, Int64(stride.ns)))
        }
    }
    public var now: SchedulerTimeType { .init(rawDispatchTime: dispatch_time(0,0)) }
    public var minimumTolerance: SchedulerTimeType.Stride { .zero }
    public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
        let options = options ?? .init()
        if let group = options.group { dispatch_group_async(group, self, options.wrap(action)) }
        else { dispatch_async(self, options.wrap(action)) }
    }
    public func schedule(after date: SchedulerTimeType, tolerance: SchedulerTimeType.Stride,
                         options: SchedulerOptions?, _ action: @escaping () -> Void) {
        let options = options ?? .init()
        if let group = options.group {
            dispatch_group_enter(group)
            dispatch_after(date._pdRaw, self, options.wrap { action(); dispatch_group_leave(group) })
        } else { dispatch_after(date._pdRaw, self, options.wrap(action)) }
    }
    public func schedule(after date: SchedulerTimeType, interval: SchedulerTimeType.Stride,
                         tolerance: SchedulerTimeType.Stride, options: SchedulerOptions?,
                         _ action: @escaping () -> Void) -> any Cancellable {
        let timer = pd_dispatch_timer(self)!
        let options = options ?? .init()
        let block = options.wrap(action)
        dispatch_source_set_event_handler(timer, block)
        dispatch_source_set_timer(timer, date._pdRaw, UInt64(max(1, interval.ns)), UInt64(max(0,tolerance.ns)))
        dispatch_activate(timer)
        return AnyCancellable { dispatch_source_cancel(timer) }
    }
}
extension OS_dispatch_queue.SchedulerTimeType {
    fileprivate var _pdRaw: UInt64 { time }
}
