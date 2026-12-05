@_spi(Testing) import SwiftUI
import Combine

final class Counter:ObservableObject {
    @Published var value:Int
    init(_ value:Int){self.value=value}
}
struct ScopedCaption:View {
    @EnvironmentObject var model:Counter
    var body:some View {Text("Inherited: \(model.value)")}
}
struct WatchedCaption:View {
    @ObservedObject var model:Counter
    var body:some View {Text("Observed: \(model.value)")}
}
struct Board:View {
    let scoped:Counter
    let watched:Counter
    var body:some View {
        VStack {
            ScopedCaption().environmentObject(scoped)
            WatchedCaption(model:watched)
        }
    }
}
@main struct ObservableProof {
    @MainActor static func main() async {
        let a=Counter(3),b=Counter(4)
        guard let ui=PDWindow(title:"Observable objects",rootView:Board(scoped:a,watched:b)) else {
            preconditionFailure("AppKit window did not open")
        }
        precondition(ui.hasText("Inherited: 3",at:0) && ui.hasText("Observed: 4",at:1))
        a.value=5
        let binding=WatchedCaption(model:b).$model.value
        binding.wrappedValue=7
        for _ in 0..<150 {
            if ui.hasText("Inherited: 5",at:0) && ui.hasText("Observed: 7",at:1) {break}
            try? await Task.sleep(nanoseconds:10_000_000)
        }
        precondition(ui.hasText("Inherited: 5",at:0) && ui.hasText("Observed: 7",at:1) && b.value==7)
        let replacement=Counter(9)
        ui.rootView=Board(scoped:replacement,watched:b)
        a.value=11
        try? await Task.sleep(nanoseconds:30_000_000)
        precondition(ui.hasText("Inherited: 9",at:0))
        ui.close()
        print("PD_SWIFTUI_OBSERVABLE_PASS Combine updates, typed environment lookup, two-way binding and replacement")
    }
}
