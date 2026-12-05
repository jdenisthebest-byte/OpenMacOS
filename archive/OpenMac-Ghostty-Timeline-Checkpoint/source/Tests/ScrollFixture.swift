@_spi(Testing) import SwiftUI

struct LongContent:View {
    var body:some View {
        VStack {
            Text(verbatim:"First row").frame(width:190,height:160)
            Text(verbatim:"Second row").frame(width:190,height:160)
            Text(verbatim:"Third row").frame(width:190,height:160)
            Text(verbatim:"Fourth row").frame(width:190,height:160)
        }
    }
}

struct ScrollRoot:View {
    var body:some View {ScrollView {LongContent()}.frame(width:205,height:96)}
}

@main struct Proof {
    @MainActor static func main() {
        guard let ui=PDWindow(title:"Native scroll fixture",rootView:ScrollRoot()) else {
            preconditionFailure("native scroll window not created")
        }
        precondition(ui.isVisible)
        guard let middle=ui.testNativeScroll(toY:120),
              let end=ui.testNativeScroll(toY:10000),
              let top=ui.testNativeScroll(toY:0) else {preconditionFailure("Missing native scroll view")}
        print("Native scroll positions: \(middle), \(end), \(top)")
        precondition(middle==120 && end>middle && end<10000 && top==0)
        ui.close()
        print("PD_SWIFTUI_NATIVE_SCROLL_PASS document movement, end clamp and return to origin")
    }
}
