@_spi(Testing) import SwiftUI

@MainActor final class Model {
    var value="One\nTwo"
    var writes=0
    var binding:Binding<String> { Binding(get:{self.value},set:{self.value=$0;self.writes += 1}) }
}

@main struct Proof {
    @MainActor static func main() {
        let model=Model()
        guard let ui=PDWindow(title:"Native editor fixture",rootView:TextEditor(text:model.binding)) else {
            preconditionFailure("native editor window not created")
        }
        precondition(ui.isVisible && ui.testNativeEditor("One\nTwo"))
        precondition(ui.testNativeEditor("\nThree é",type:true))
        precondition(model.value=="One\nTwo\nThree é" && model.writes==1)
        model.value="Replacement\n世界"
        ui.rootView=TextEditor(text:model.binding)
        precondition(ui.testNativeEditor("Replacement\n世界") && model.writes==1)
        ui.close()
        print("PD_SWIFTUI_NATIVE_EDITOR_PASS multiline native edits, Unicode, binding update without feedback")
    }
}
