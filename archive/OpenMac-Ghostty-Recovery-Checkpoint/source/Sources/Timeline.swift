public import Foundation
import PackedAppKit

public protocol TimelineSchedule {
    associatedtype Entries: Sequence where Entries.Element == Date
    typealias Mode = TimelineScheduleMode
    func entries(from startDate:Date,mode:Mode)->Entries
}
public enum TimelineScheduleMode: Sendable {case normal,lowFrequency}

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
@MainActor private final class TimelineTickBox {
    var tick:(()->Void)?
}
private func timelineFire(_ raw:UnsafeMutableRawPointer) {
    let address=UInt(bitPattern:raw)
    MainActor.assumeIsolated {
        guard let pointer=UnsafeMutableRawPointer(bitPattern:address) else {return}
        Unmanaged<TimelineTickBox>.fromOpaque(pointer).takeUnretainedValue().tick?()
    }
}

@MainActor private struct TimelineHost<S:TimelineSchedule,V:View>:NSViewRepresentable {
    let owner:TimelineView<S,V>
    final class Coordinator {
        var owner:TimelineView<S,V>
        var child:NSHostingView<V>?
        var iterator:S.Entries.Iterator?
        var next:Date?
        var timer:UnsafeMutableRawPointer?
        @MainActor private lazy var tickBox:TimelineTickBox = {
            let box=TimelineTickBox()
            box.tick={ [weak self] in self?.tick() }
            return box
        }()
        init(_ owner:TimelineView<S,V>) {self.owner=owner}
        @MainActor func reload(_ newOwner:TimelineView<S,V>,_ child:NSHostingView<V>) {
            cancel()
            owner=newOwner;self.child=child
            let now=Date()
            iterator=owner.schedule.entries(from:now,mode:.normal).makeIterator()
            let first=iterator?.next()
            if let first, first <= now {
                paint(first); next=iterator?.next()
            } else {
                paint(now);next=first
            }
            arm()
        }
        @MainActor func paint(_ date:Date) {
            let cadence:TimelineView<S,V>.Cadence = S.self == EveryMinuteTimelineSchedule.self ? .minutes : .live
            child?.rootView=owner.render(.init(date:date,cadence:cadence))
        }
        @MainActor func arm() {
            guard let next else {return}
            let after=next.timeIntervalSince(Date())
            timer=pd_sui_start_timer(after,Unmanaged.passUnretained(tickBox).toOpaque(),timelineFire)
        }
        @MainActor func tick() {
            pd_sui_stop_timer(timer);timer=nil
            guard var due=next else {return}
            next=iterator?.next()
            let now=Date()
            for _ in 0..<4096 {
                guard let following=next, following > due else {next=nil;break}
                if following>now {break}
                due=following;next=iterator?.next()
            }
            paint(due)
            arm()
        }
        @MainActor func cancel() {pd_sui_stop_timer(timer);timer=nil;iterator=nil;next=nil}
    }
    func makeCoordinator()->Coordinator {Coordinator(owner)}
    func makeNSView(context:Context)->NSHostingView<V> {
        NSHostingView(rootView:owner.render(.init(date:Date(),cadence:.live)))
    }
    func updateNSView(_ view:NSHostingView<V>,context:Context) {context.coordinator.reload(owner,view)}
    static func dismantleNSView(_ view:NSHostingView<V>,coordinator:Coordinator) {
        coordinator.cancel();coordinator.child=nil
    }
}
