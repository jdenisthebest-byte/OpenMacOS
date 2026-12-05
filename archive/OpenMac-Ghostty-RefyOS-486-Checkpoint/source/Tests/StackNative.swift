@_spi(Testing) import SwiftUI
import PackedAppKit

@main struct Probe {
    @MainActor static func main() {
        let root=VStack {
            HStack {Text("left");Text("right")}
            ZStack {Text("layer-a");Text("layer-b")}
        }
        guard let window=PDWindow(title:"Stack runtime",rootView:root) else {fatalError("window")}
        let outcomes=(window.hasText("left",at:0),window.hasText("right",at:1),
                      window.hasText("layer-a",at:2),window.hasText("layer-b",at:3))
        print("PD_STACK_MOUNT \(outcomes)")
        precondition(outcomes.0 && outcomes.1 && outcomes.2 && outcomes.3)
        window.close()
        print("PD_SWIFTUI_NATIVE_STACKS_PASS")
    }
}
