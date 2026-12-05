@_spi(Testing) import SwiftUI

@MainActor final class Counter {var text="";var committed=0;var inherited=0}
@main struct Probe {
    @MainActor static func main() {
        let c=Counter()
        let binding=Binding<String>(get:{c.text},set:{c.text=$0})
        let root=TextField(LocalizedStringKey("Value"),text:binding,onEditingChanged:{_ in},
                onCommit:{c.committed+=1}).onSubmit {c.inherited+=1}
        guard let field=PDWindow(title:"Submit",rootView:root) else {fatalError("field")}
        precondition(field.type("test-data",at:0) && c.text=="test-data" && c.committed==0)
        let accepted=field.testSubmit(0)
        print("PD_SUBMIT dispatch=\(accepted) onCommit=\(c.committed) onSubmit=\(c.inherited)")
        precondition(accepted && c.committed==1 && c.inherited==1)
        field.close()
        let order=ZStack {Text("front").zIndex(1);Text("back").zIndex(-1)}
        guard let layers=PDWindow(title:"Layer ordering",rootView:order) else {fatalError("layers")}
        precondition(layers.hasText("back",at:0) && layers.hasText("front",at:1))
        layers.close()
        print("PD_SWIFTUI_NATIVE_SUBMIT_ZINDEX_PASS")
    }
}
