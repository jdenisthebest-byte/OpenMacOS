@_spi(Testing) import SwiftUI
@MainActor final class Counter { var value=0 }
@main struct Probe {
    @MainActor static func main() {
        let c=Counter()
        let root=Text("volume").accessibilityLabel(LocalizedStringKey("Volume"))
            .accessibilityHint(LocalizedStringKey("Adjust level"))
            .accessibilityValue("ten").accessibilityAddTraits(.isButton)
            .accessibilityAdjustableAction{c.value += $0 == .increment ? 1 : -1}
        guard let window=PDWindow(title:"Accessibility fixture",rootView:root) else {fatalError("window")}
        let state=[window.testAccessibility(0),window.testAccessibility(1),window.testAccessibility(2),window.testAccessibility(3)]
        print("PD_AX label=\(state[0] ?? "nil") help=\(state[1] ?? "nil") value=\(state[2] ?? "nil") role=\(state[3] ?? "nil")")
        precondition(state[0]=="Volume" && state[1]=="Adjust level" && state[2]=="ten" && (state[3]=="AXButton" || state[3]=="NSAccessibilityButtonRole"))
        precondition(window.testAccessibilityAdjustment(1) && c.value==1)
        precondition(window.testAccessibilityAdjustment(-1) && c.value==0)
        window.close()
        print("PD_SWIFTUI_NATIVE_ACCESSIBILITY_PASS")
    }
}
