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
    @MainActor static func main() {
        let dates=SeenDates()
        let host=NSHostingView(rootView:AnyView(TimelineView<AnimationTimelineSchedule,Text>(AnimationTimelineSchedule(minimumInterval:0.03)) { context in
            dates.text(context.date)
        }))
        host.setFrameSize(CGSize(width:300,height:120))
        guard let window=pd_test_display_host(host) else {fatalError("window")}
        for _ in 0..<12 {pd_sui_test_pump(0.03)}
        let running=Set(dates.dates).count
        precondition(running>=3,"timeline updates: \(dates.dates)")
        host.rootView=AnyView(TimelineView<AnimationTimelineSchedule,Text>(AnimationTimelineSchedule(minimumInterval:0.03,paused:true)) { context in
            dates.text(context.date)
        })
        let paused=dates.dates.count
        for _ in 0..<8 {pd_sui_test_pump(0.03)}
        precondition(paused==dates.dates.count,"the paused schedule kept sending updates")
        host.rootView=AnyView(EmptyView())
        pd_test_close_host(window)
        print("PD_SWIFTUI_TIMELINE_NATIVE_PASS running=\(running) paused=\(dates.dates.count-paused)")
    }
}
