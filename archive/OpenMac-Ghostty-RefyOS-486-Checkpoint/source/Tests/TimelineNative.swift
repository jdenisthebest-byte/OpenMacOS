import SwiftUI
import Foundation
import PackedAppKit

@MainActor final class SeenDates {
    var dates:[Double]=[]
    func text(_ date:Date)->Text {
        dates.append(date.timeIntervalSinceReferenceDate)
        return Text("timeline")
    }
}

@main struct Probe {
    typealias AnimationHost=TimelineView<AnimationTimelineSchedule,Text>

    @MainActor static func pump(_ n:Int=12) {
        for _ in 0..<n {pd_sui_test_pump(0.03)}
    }
    @MainActor static func animate(_ dates:SeenDates,paused:Bool=false)->AnyView {
        AnyView(AnimationHost(.animation(minimumInterval:0.03,paused:paused)) {context in
            dates.text(context.date)
        })
    }
    @MainActor static func main() {
        let now=Date(timeIntervalSinceReferenceDate:121.25)
        let reference=Date(timeIntervalSinceReferenceDate:100)
        let periodic=PeriodicTimelineSchedule.periodic(from:reference,by:10)
        precondition(periodic.entries(from:now,mode:.normal).prefix(3).map(\.timeIntervalSinceReferenceDate)==[130,140,150])
        let invalid=PeriodicTimelineSchedule.periodic(from:reference,by:.infinity)
        precondition(Array(invalid.entries(from:now,mode:.normal).prefix(2)).isEmpty)
        precondition(EveryMinuteTimelineSchedule.everyMinute.entries(from:now,mode:.normal).prefix(2)
            .map(\.timeIntervalSinceReferenceDate)==[180,240])
        let explicit=ExplicitTimelineSchedule([now.addingTimeInterval(1),reference,now,now])
        precondition(explicit.entries(from:now,mode:.normal)==[now,now.addingTimeInterval(1)])

        let initial=SeenDates(), replacement=SeenDates()
        let baseline=pd_sui_test_live_timers()
        var host:NSHostingView<AnyView>?=NSHostingView(rootView:animate(initial))
        host?.setFrameSize(CGSize(width:300,height:120))
        guard let window=host.flatMap(pd_test_display_host) else {fatalError("window")}
        pump()
        let running=Set(initial.dates).count
        print("PD_TIMELINE_RUNNING distinct=\(running) timers=\(pd_sui_test_live_timers())")
        precondition(running>=3 && pd_sui_test_live_timers()==baseline+1,"running view requires one timer")

        for i in 0..<10 {
            let w=Double(280+i)
            host?.setFrameSize(CGSize(width:CGFloat(w),height:120))
        }
        print("PD_TIMELINE_RESIZE timers=\(pd_sui_test_live_timers())")
        precondition(pd_sui_test_live_timers()==baseline+1,"resize multiplied timers")

        host?.rootView=animate(replacement)
        let oldCount=initial.dates.count
        pump()
        let replacementRunning=Set(replacement.dates).count
        print("PD_TIMELINE_REPLACE old=\(initial.dates.count-oldCount) distinct=\(replacementRunning) timers=\(pd_sui_test_live_timers())")
        precondition(initial.dates.count==oldCount && replacementRunning>=3,"old view received callbacks after replacement")

        pd_test_show_host(window,0)
        let hidden=replacement.dates.count
        pump(10)
        print("PD_TIMELINE_HIDE delta=\(replacement.dates.count-hidden) timers=\(pd_sui_test_live_timers())")
        precondition(replacement.dates.count==hidden,"hidden window consumed render callbacks")
        pd_test_show_host(window,1)
        pump(10)
        print("PD_TIMELINE_SHOW delta=\(replacement.dates.count-hidden) timers=\(pd_sui_test_live_timers())")
        precondition(replacement.dates.count>hidden,"timer did not resume when the window returned")

        host?.rootView=animate(replacement,paused:true)
        let paused=replacement.dates.count
        pump(8)
        print("PD_TIMELINE_PAUSE delta=\(replacement.dates.count-paused) timers=\(pd_sui_test_live_timers())")
        precondition(paused==replacement.dates.count && pd_sui_test_live_timers()==baseline,"pause failed to release timer")

        host?.rootView=animate(replacement)
        pump(6)
        print("PD_TIMELINE_UNPAUSE timers=\(pd_sui_test_live_timers())")
        precondition(pd_sui_test_live_timers()==baseline+1,"unpause did not restore a timer")
        host?.rootView=AnyView(EmptyView())
        let removed=replacement.dates.count
        print("PD_TIMELINE_REMOVE timers=\(pd_sui_test_live_timers())")
        precondition(pd_sui_test_live_timers()==baseline,"unmount left a timer")
        pump(6)
        print("PD_TIMELINE_REMOVE_DELTA delta=\(replacement.dates.count-removed)")
        precondition(replacement.dates.count==removed,"unmounted view received stale callbacks")

        host?.rootView=animate(replacement)
        pump(6)
        pd_test_close_host(window)
        let closed=replacement.dates.count
        pump(8)
        print("PD_TIMELINE_CLOSE delta=\(replacement.dates.count-closed)")
        precondition(replacement.dates.count==closed,"closed window received stale callbacks")
        host=nil
        pump(8)
        print("PD_TIMELINE_RELEASE timers=\(pd_sui_test_live_timers())")
        precondition(pd_sui_test_live_timers()==baseline,"host destruction left a timer")
        print("PD_SWIFTUI_TIMELINE_LIFECYCLE_PASS running=\(running) replacement=\(replacementRunning) liveTimers=\(pd_sui_test_live_timers())")
    }
}
