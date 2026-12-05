@_spi(Testing) import SwiftUI

struct ActiveName:FocusedValueKey { typealias Value=String }
extension FocusedValues {
    var fieldName:String? {
        get{self[ActiveName.self]}
        set{self[ActiveName.self]=newValue}
    }
}
struct FocusForm:View {
    enum Field:Hashable {case first,second}
    @FocusState var focus:Field?
    @State var first=""
    @State var second=""
    @FocusedValue(\.fieldName) var fieldName:String?
    var body:some View {
        VStack {
            Text("Focused: \(fieldName ?? "none")")
            TextField("First",text:$first).focused($focus,equals:.first).focusedValue(\.fieldName,"First")
            TextField("Second",text:$second).focused($focus,equals:.second).focusedValue(\.fieldName,"Second")
        }
    }
}
@main struct PrintFocus {
    @MainActor static func main(){
        let root=FocusForm()
        guard let ui=PDWindow(title:"Native focus fixture",rootView:root) else {
            preconditionFailure("Window creation failed")
        }
        ui.rootView.focus = .second
        print("Second focus: \(ui.nativeFocusedIndex())")
        precondition(ui.nativeFocusedIndex()==2 && ui.hasText("Focused: Second",at:0))
        precondition(ui.type("Unicode ét",at:2) && ui.rootView.second=="Unicode ét")
        ui.rootView.focus = .first
        precondition(ui.nativeFocusedIndex()==1 && ui.hasText("Focused: First",at:0))
        ui.rootView.focus = nil
        precondition(ui.nativeFocusedIndex()<0 && ui.hasText("Focused: none",at:0))
        ui.close()
        print("PD_SWIFTUI_NATIVE_FOCUS_PASS real responder changes, live scoped values, typing to the selected control")
    }
}
