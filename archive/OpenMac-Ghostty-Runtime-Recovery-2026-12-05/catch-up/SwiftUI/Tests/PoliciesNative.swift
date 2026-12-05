@_spi(Testing) import SwiftUI
@main struct Probe {
    @MainActor static func main() {
        guard let normal=PDWindow(title:"Default selection",rootView:Text("label")),
              let selectable=PDWindow(title:"Text selection",rootView:Text("select me").textSelection(.enabled)) else {
            fatalError("window")
        }
        let a=normal.testSelectable(0),b=selectable.testSelectable(0)
        print("PD_TEXT_SELECTION default=\(a) enabled=\(b)")
        precondition(!a && b && selectable.hasText("select me",at:0))
        normal.close();selectable.close()
        print("PD_SWIFTUI_NATIVE_TEXT_SELECTION_PASS")
    }
}
