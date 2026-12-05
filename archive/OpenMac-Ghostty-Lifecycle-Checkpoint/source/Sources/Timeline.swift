public import Foundation
import PackedAppKit

public protocol TimelineSchedule {
    associatedtype Entries: Sequence where Entries.Element == Date
    typealias Mode = TimelineScheduleMode
    func entries(from startDate:Date,mode:Mode)->Entries
}
public enum TimelineScheduleMode: Equatable,Sendable {case normal,lowFrequency}

public struct AnimationTimelineSchedule: TimelineSchedule,Sendable {
    public let minimumInterval:Double?
    public let paused:Bool
    public init(minimumInterval:Double?=nil,paused:Bool=false) {
        self.minimumInterval=minimumInterval; self.paused=paused
    }
    public func entries(from startDate:Date,mode:TimelineScheduleMode)->AnySequence<Date> {
        let requested=minimumInterval ?? 1.0/60
        let interval=requested.isFinite ? max(1.0/120,requested) : 1.0/60
        return timelineSequence(startDate, mode == .lowFrequency ? max(interval,1) : interval, paused)
    }
}
public struct EveryMinuteTimelineSchedule:TimelineSchedule,Sendable {
    public init(){}
    public func entries(from startDate:Date,mode:TimelineScheduleMode)->AnySequence<Date> {
        let start=startDate.timeIntervalSinceReferenceDate
        let next=Date(timeIntervalSinceReferenceDate:(start/60).rounded(.up)*60)
        return timelineSequence(next,60,false)
    }
}
public struct PeriodicTimelineSchedule: TimelineSchedule,Sendable {
    public let startDate:Date
    public let interval:Double
    public init(from startDate:Date,by interval:Double) {
        self.startDate=startDate; self.interval=interval
    }
    public func entries(from start:Date,mode:TimelineScheduleMode)->AnySequence<Date> {
        guard interval.isFinite, interval>0, startDate.timeIntervalSinceReferenceDate.isFinite else {
            return AnySequence([])
        }
        let step=max(1.0/120,interval)
        let distance=start.timeIntervalSince(startDate)
        guard distance.isFinite else {return AnySequence([])}
        let multiples=max(0,(distance/step).rounded(.up))
        let delta=multiples*step
        guard delta.isFinite else {return AnySequence([])}
        return timelineSequence(startDate.addingTimeInterval(delta),step,false)
    }
}
public struct ExplicitTimelineSchedule<Entries:Sequence>:TimelineSchedule where Entries.Element==Date {
    private let dates:[Date]
    public init(_ dates:Entries) {
        self.dates=dates.prefix(65536).filter {$0.timeIntervalSinceReferenceDate.isFinite}.sorted()
    }
    public func entries(from startDate:Date,mode:TimelineScheduleMode)->[Date] {
        var previous:Date?
        return dates.filter {
            guard $0>=startDate && $0 != previous else {return false}
            previous=$0
            return true
        }
    }
}
public extension TimelineSchedule where Self==AnimationTimelineSchedule {
    static var animation:Self {.init()}
    static func animation(minimumInterval:Double?=nil,paused:Bool=false)->Self {
        .init(minimumInterval:minimumInterval,paused:paused)
    }
}
public extension TimelineSchedule where Self==EveryMinuteTimelineSchedule {
    static var everyMinute:Self {.init()}
}
public extension TimelineSchedule where Self==PeriodicTimelineSchedule {
    static func periodic(from start:Date,by interval:Double)->Self {.init(from:start,by:interval)}
}
public extension TimelineSchedule {
    static func explicit<S:Sequence>(_ dates:S)->Self where Self==ExplicitTimelineSchedule<S>,S.Element==Date {
        .init(dates)
    }
}
private func timelineSequence(_ start:Date,_ interval:Double,_ paused:Bool)->AnySequence<Date> {
    AnySequence {
        var next=start
        var done=false
        return AnyIterator<Date> {
            guard !done else {return nil}
            defer {if paused {done=true} else {next=next.addingTimeInterval(interval)}}
            return next
        }
    }
}

public struct TimelineView<Schedule:TimelineSchedule,Content> {
    public struct Context {
        public let date:Date
        public let cadence:Cadence
    }
    public enum Cadence: Int, Comparable, Sendable {
        case live,seconds,minutes
        public static func <(lhs:Self,rhs:Self) -> Bool {lhs.rawValue<rhs.rawValue}
    }
    let schedule:Schedule
    let render:(Context)->Content
}
public extension TimelineView where Content: View {
    @MainActor init(_ schedule:Schedule,@ViewBuilder content:@escaping (Context)->Content) {
        self.schedule=schedule; self.render=content
    }
}
extension TimelineView:View where Content:View {
    public var body: some View {TimelineHost(owner:self)}
}
@MainActor final class TimelineTickBox {
    var tick:(()->Void)?
}
private func releaseTimelineTick(_ raw:UnsafeMutableRawPointer) {
    Unmanaged<TimelineTickBox>.fromOpaque(raw).release()
}
private func timelineFire(_ raw:UnsafeMutableRawPointer) {
    let address=UInt(bitPattern:raw)
    MainActor.assumeIsolated {
        guard let pointer=UnsafeMutableRawPointer(bitPattern:address) else {return}
        // The callback may cancel its own native timer. Keep the box alive
        // until its callback stack has unwound even when the timer releases it.
        let box=Unmanaged<TimelineTickBox>.fromOpaque(pointer).takeUnretainedValue()
        withExtendedLifetime(box) {box.tick?()}
    }
}

@MainActor final class TimelineTimer {
    private var address:UInt
    init(after:Double,box:TimelineTickBox) {
        address=pd_sui_start_timer(after,Unmanaged.passRetained(box).toOpaque(),timelineFire,releaseTimelineTick).map {UInt(bitPattern:$0)} ?? 0
    }
    func cancel() {
        guard let pointer=UnsafeMutableRawPointer(bitPattern:address) else {return}
        address=0
        pd_sui_stop_timer(pointer)
    }
    deinit {
        let address=self.address
        guard address != 0 else {return}
        Task { @MainActor in pd_sui_stop_timer(UnsafeMutableRawPointer(bitPattern:address)) }
    }
}

@MainActor private final class TimelineWindowWatch {
    private var address:UInt
    init(_ view:NSView,box:TimelineTickBox) {
        address=pd_sui_watch_window_close(view,Unmanaged.passRetained(box).toOpaque(),timelineFire,releaseTimelineTick)
            .map {UInt(bitPattern:$0)} ?? 0
    }
    func cancel() {
        guard let pointer=UnsafeMutableRawPointer(bitPattern:address) else {return}
        address=0
        pd_sui_unwatch_window_close(pointer)
    }
    deinit {
        let address=self.address
        guard address != 0 else {return}
        Task { @MainActor in pd_sui_unwatch_window_close(UnsafeMutableRawPointer(bitPattern:address)) }
    }
}

private enum ScheduleIdentity:Equatable {
    case animation(Double?,Bool)
    case everyMinute
    case periodic(Date,Double)
}
private func scheduleIdentity<S>(_ schedule:S)->ScheduleIdentity? {
    if let animation=schedule as? AnimationTimelineSchedule {
        return .animation(animation.minimumInterval,animation.paused)
    }
    if schedule is EveryMinuteTimelineSchedule {return .everyMinute}
    if let periodic=schedule as? PeriodicTimelineSchedule {
        return .periodic(periodic.startDate,periodic.interval)
    }
    return nil
}

@MainActor private struct TimelineHost<S:TimelineSchedule,V:View>:NSViewRepresentable {
    let owner:TimelineView<S,V>
    @MainActor final class Coordinator {
        var owner:TimelineView<S,V>
        weak var child:NSHostingView<V>?
        var iterator:S.Entries.Iterator?
        var next:Date?
        var lastDelivered:Date?
        var timer:TimelineTimer?
        var watch:TimelineWindowWatch?
        private lazy var closeBox:TimelineTickBox = {
            let box=TimelineTickBox()
            box.tick={ [weak self] in self?.cancel() }
            return box
        }()
        var generation:UInt64=0
        var attached=false
        private lazy var tickBox:TimelineTickBox = {
            let box=TimelineTickBox()
            box.tick={ [weak self] in self?.tick() }
            return box
        }()

        init(_ owner:TimelineView<S,V>) {self.owner=owner}
        func reload(_ newOwner:TimelineView<S,V>,_ child:NSHostingView<V>) {
            let previousIdentity=scheduleIdentity(owner.schedule)
            let newIdentity=scheduleIdentity(newOwner.schedule)
            let reuse=attached && self.child === child && previousIdentity != nil && previousIdentity==newIdentity
            owner=newOwner;self.child=child
            if reuse {
                if let previous=lastDelivered {paint(previous,expected:generation)}
                return
            }
            cancel()
            attached=true
            watch=TimelineWindowWatch(child,box:closeBox)
            let current=generation
            let now=Date()
            iterator=owner.schedule.entries(from:now,mode:.normal).makeIterator()
            let first=nextFinite()
            if let first, first <= now {
                next=nextFinite(after:first)
                paint(first,expected:current)
            } else {
                next=first
                paint(now,expected:current)
            }
            arm(expected:current)
        }
        func nextFinite(after previous:Date?=nil)->Date? {
            for _ in 0..<128 {
                guard let candidate=iterator?.next() else {return nil}
                if candidate.timeIntervalSinceReferenceDate.isFinite && (previous.map{candidate>$0} ?? true) {
                    return candidate
                }
            }
            // Bound broken custom iterators which never yield a usable date.
            iterator=nil
            return nil
        }
        func paint(_ date:Date,expected:UInt64) {
            guard generation==expected, attached else {return}
            let cadence:TimelineView<S,V>.Cadence = S.self == EveryMinuteTimelineSchedule.self ? .minutes : .live
            lastDelivered=date
            let content=owner.render(.init(date:date,cadence:cadence))
            guard generation==expected,attached else {return}
            child?.rootView=content
        }
        func arm(expected:UInt64,visibilityRetry:Bool=false) {
            guard generation==expected,attached,let next else {return}
            timer?.cancel()
            let delay=visibilityRetry ? 0.10 : min(next.timeIntervalSince(Date()),3600)
            timer=TimelineTimer(after:delay,box:tickBox)
        }
        func tick() {
            let current=generation
            timer?.cancel();timer=nil
            guard attached,let child,var due=next else {return}
            guard pd_sui_view_has_visible_window(child)==1 else {
                // Retained but hidden windows must not invoke the view builder.
                arm(expected:current,visibilityRetry:true)
                return
            }
            let now=Date()
            guard due<=now else {arm(expected:current);return}
            next=nextFinite(after:due)
            for _ in 0..<4096 {
                guard let following=next,following<=now else {break}
                due=following;next=nextFinite(after:due)
            }
            paint(due,expected:current)
            arm(expected:current)
        }
        func cancel() {
            generation &+= 1
            attached=false
            watch?.cancel();watch=nil
            timer?.cancel();timer=nil
            iterator=nil;next=nil;lastDelivered=nil
        }
    }
    func makeCoordinator()->Coordinator {Coordinator(owner)}
    func makeNSView(context:Context)->NSHostingView<V> {
        let now=Date()
        let cadence:TimelineView<S,V>.Cadence = S.self == EveryMinuteTimelineSchedule.self ? .minutes : .live
        return NSHostingView(rootView:owner.render(.init(date:now,cadence:cadence)))
    }
    func updateNSView(_ view:NSHostingView<V>,context:Context) {context.coordinator.reload(owner,view)}
    static func dismantleNSView(_ view:NSHostingView<V>,coordinator:Coordinator) {
        coordinator.cancel();coordinator.child=nil
    }
}
