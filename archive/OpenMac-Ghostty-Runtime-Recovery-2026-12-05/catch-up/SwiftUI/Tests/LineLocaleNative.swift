@_spi(Testing) import SwiftUI
@main struct Probe {
    @MainActor static func main() {
        let key:LocalizedStringKey="port \(UInt(42),specifier:"%04u") level \(1.25,specifier:"%.1f")"
        let label=Text(key).lineLimit(1)
        guard let native=PDWindow(title:"Line and locale",width:250,height:110,rootView:label),
              let frame=native.testLeafFrame(0) else {fatalError("window")}
        let formatted=native.hasText("port 0042 level 1.2",at:0)
        print("PD_LINE_LOCALE frameHeight=\(frame.3) limits=\(native.testLineLimit(0)) formatted=\(formatted)")
        precondition(frame.3==20 && native.testLineLimit(0)==1 && formatted)
        native.close()
        print("PD_SWIFTUI_NATIVE_LINE_LOCALE_PASS")
    }
}
