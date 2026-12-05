@_spi(Testing) import SwiftUI

@MainActor final class Counter {var value=0}
@main struct Probe {
    @MainActor static func main() {
        let count=Counter()
        guard let window=PDWindow(title:"Shortcut verification",
            rootView:Button("Shortcut test"){count.value+=1}.keyboardShortcut(.init("k"),modifiers:[.command,.shift])) else {fatalError("window")}
        precondition(!window.testShortcut(.init("k"),modifiers:[.command],index:0))
        precondition(!window.testShortcut(.init("a"),modifiers:[.command,.shift],index:0))
        let triggered=window.testShortcut(.init("k"),modifiers:[.command,.shift],index:0)
        print("PD_KEYBOARD_MATCH recognized=\(triggered) actions=\(count.value)")
        precondition(triggered && count.value==1)
        window.close()
        print("PD_SWIFTUI_NATIVE_KEYBOARD_SHORTCUT_PASS")
    }
}
