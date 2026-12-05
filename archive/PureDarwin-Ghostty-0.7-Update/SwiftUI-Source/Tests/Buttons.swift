@_spi(Testing) import SwiftUI

@MainActor final class Clicks {var count=0}
struct LabelStyle:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        if configuration.isPressed { Text("Held") }
        else {configuration.label}
    }
}
struct Menu:View {
    var clicks:Clicks
    var body:some View {
        VStack {
            Button("Publish"){clicks.count+=1}.buttonStyle(LabelStyle())
            Button("Plain"){}.buttonStyle(.plain)
            Button("Primary"){}.buttonStyle(.borderedProminent)
        }
    }
}
@main struct Proof {
    @MainActor static func main() {
        let clicks=Clicks()
        guard let win=PDWindow(title:"Style fixture",rootView:Menu(clicks:clicks)) else {
            preconditionFailure("native button window creation failed")
        }
        precondition(win.hasText("Publish",at:0))
        precondition(win.press(true,at:0) && win.hasText("Held",at:0) && clicks.count==0)
        precondition(win.press(false,at:0) && win.hasText("Publish",at:0) && clicks.count==0)
        precondition(win.click(0) && clicks.count==1)
        precondition(win.nativeButtonStyle(at:1)==1 && win.nativeButtonStyle(at:2)==2)
        win.close()
        print("PD_SWIFTUI_BUTTON_STYLE_PASS native press and release restyle, action once, plain and prominent controls")
    }
}
