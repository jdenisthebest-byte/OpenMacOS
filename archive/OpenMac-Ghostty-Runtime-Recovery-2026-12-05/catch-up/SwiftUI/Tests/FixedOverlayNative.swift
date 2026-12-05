@_spi(Testing) import SwiftUI
@main struct Probe {
    @MainActor static func main() {
        let long=Text("012345678901234567890123456789")
        guard let normal=PDWindow(title:"Normal text",width:130,rootView:long),
              let ideal=PDWindow(title:"Ideal text",width:130,rootView:long.fixedSize(horizontal:true,vertical:false)),
              let layers=PDWindow(title:"Overlay layout",width:200,height:120,
                   rootView:Text("base").overlay(alignment:.bottomTrailing){Text("front")}),
              let a=normal.testLeafFrame(0),let b=ideal.testLeafFrame(0),
              let back=layers.testLeafFrame(0),let front=layers.testLeafFrame(1) else {fatalError("missing frames")}
        print("PD_FIXED_OVERLAY normal=\(a.2) ideal=\(b.2) overlay=\(front.0),\(front.1)")
        precondition(b.2>a.2 && a.3==b.3)
        precondition(front.0>back.0 && front.1>back.1 &&
            abs(front.0+front.2-back.0-back.2)<0.01 && abs(front.1+front.3-back.1-back.3)<0.01)
        precondition(layers.hasText("base",at:0) && layers.hasText("front",at:1))
        normal.close();ideal.close();layers.close()
        print("PD_SWIFTUI_NATIVE_FIXED_OVERLAY_PASS")
    }
}
