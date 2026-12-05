@_spi(Testing) import SwiftUI
import CoreGraphics

struct Measured:View {
    let size:CoreGraphics.CGFloat
    var body:some View {
        GeometryReader { geometry in
            Text(verbatim:"Size \(Int(geometry.size.width.native)) x \(Int(geometry.size.height.native))")
        }
        .padding(.init(top:3,leading:7,bottom:5,trailing:11))
        .frame(width:size,height:100,alignment:.topLeading)
    }
}
@main struct LayoutProof {
    @MainActor static func main() {
        precondition(MemoryLayout<CoreGraphics.CGFloat>.size==8)
        precondition(EdgeInsets(_all:6).leading.native==6 && Edge.Set.horizontal.contains(.trailing))
        guard let ui=PDWindow(title:"Native layout fixture",rootView:Measured(size:160)) else {
            preconditionFailure("native layout window was not created")
        }
        precondition(ui.isVisible && ui.hasText("Size 142 x 92",at:0))
        ui.rootView=Measured(size:150)
        precondition(ui.hasText("Size 132 x 92",at:0))
        ui.close()
        print("PD_SWIFTUI_LAYOUT_GEOMETRY_PASS exact scalar layout, native label geometry, frame and asymmetric insets")
    }
}
