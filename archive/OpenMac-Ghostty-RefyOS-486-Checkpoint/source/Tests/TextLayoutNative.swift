@_spi(Testing) import SwiftUI

@main struct Probe {
    @MainActor static func main() {
        let root=Text("UTF-8 layout αé").multilineTextAlignment(.trailing).truncationMode(.middle)
        guard let window=PDWindow(title:"Text metrics",rootView:root),
              let layout=window.testLabelMetrics(0) else {fatalError("missing native label")}
        print("PD_TEXT_METRICS alignment=\(layout.0) breakMode=\(layout.1)")
        precondition(layout.0==1 && layout.1==5 && window.hasText("UTF-8 layout αé",at:0))
        window.close()
        print("PD_SWIFTUI_NATIVE_TEXT_LAYOUT_PASS")
    }
}
