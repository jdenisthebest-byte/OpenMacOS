@_spi(Testing) import SwiftUI

struct EditorModel {
    var text = ""
    var submitted = 0
}
struct Content: View {
    @State var model = EditorModel()
    @State var showRows = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Status: \(model.text) (\(model.submitted))")
            TextField("Text", text: $model.text)
            HStack {
                Button("Submit") { if !model.text.isEmpty { model.submitted += 1 } }
                Button("Rows") { showRows.toggle() }
            }
            if showRows {
                ForEach([10,20,20,30], id: \.self) { Text("Row \($0)") }
            } else {
                Group { Text("No rows") }
            }
            Spacer(minLength: 5)
        }.padding(8)
    }
}
@main struct Fixture {
    @MainActor static func main() {
        let root = Content()
        guard let window = PDWindow(title: "SwiftUI on PureDarwin", height: 410, rootView: root) else {
            fatalError("AppKit window creation failed")
        }
        defer { window.close() }
        precondition(window.isVisible)
        precondition(window.hasText("Status:  (0)", at: 0) && window.hasText("No rows", at: 4))
        precondition(window.click(2) && window.hasText("Status:  (0)", at: 0))
        precondition(window.type("café 世界", at: 1) && root.model.text == "café 世界")
        precondition(window.click(2) && window.click(2))
        precondition(window.hasText("Status: café 世界 (2)", at: 0))
        precondition(window.click(3) && window.hasText("Row 10", at: 4))
        precondition(window.hasText("Row 20", at: 5) && window.hasText("Row 30", at: 6))
        precondition(!window.hasText("Row 20", at: 7))
        precondition(window.click(3) && window.hasText("No rows", at: 4))
        precondition(!window.hasText("Row 30", at: 6))
        root.model.text = "outside AppKit callback"
        precondition(window.hasText("Status: outside AppKit callback (2)", at: 0))
        let constant = Binding.constant("frozen")
        constant.wrappedValue = "ignored"
        precondition(constant.wrappedValue == "frozen")
        print("PD_NATIVE_SWIFTUI_VM_PASS window-visible binding-unicode swift-state appkit-button conditional-foreach programmatic-rerender")
    }
}
