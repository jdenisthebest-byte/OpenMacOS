@_spi(Testing) import SwiftUI
import PackedAppKit

@MainActor final class ProxyBox {
    var current:ScrollViewProxy?
    func save<P:View>(_ proxy:ScrollViewProxy,_ view:P)->P {current=proxy;return view}
}
@main struct Probe {
    @MainActor static func main() {
        guard let margin=PDWindow(title:"Normal",rootView:Text("safe")),
              let full=PDWindow(title:"Top",rootView:Text("safe").ignoresSafeArea(.container,edges:[.top,.leading])),
              let keyboard=PDWindow(title:"Keyboard only",rootView:Text("safe").ignoresSafeArea(.keyboard,edges:.all)),
              let a=margin.testLeafFrame(0),let b=full.testLeafFrame(0),let c=keyboard.testLeafFrame(0) else {fatalError("layout")}
        print("PD_SAFE_AREA baseline=\(a.0),\(a.1) ignoreTopLeading=\(b.0),\(b.1) keyboard=\(c.0),\(c.1)")
        precondition(a.0==12 && a.1==12 && b.0==0 && b.1==0 && c.0==12 && c.1==12)
        margin.close();full.close();keyboard.close()
        let box=ProxyBox()
        let content=ScrollViewReader { proxy in
            box.save(proxy,ScrollView {
                VStack {
                    ForEach(Array(0..<25),id:\.self) { i in
                        Text("row \(i)").id(i)
                    }
                }
            })
        }
        guard let native=PDWindow(title:"Native scroll target",height:220,rootView:content),
              let proxy=box.current,let before=native.testNativeScrollY() else {fatalError("scroll registration")}
        proxy.scrollTo(0,anchor:.topLeading)
        let head=native.testNativeScrollY()!
        proxy.scrollTo(24,anchor:.bottomTrailing)
        let tail=native.testNativeScrollY()!
        proxy.scrollTo(777_777,anchor:.center)
        let missing=native.testNativeScrollY()!
        print("PD_SCROLL_ID before=\(before) top=\(head) bottom=\(tail) missing=\(missing)")
        precondition(abs(head-tail)>250 && tail==missing)
        native.close()
        proxy.scrollTo(0)
        print("PD_SWIFTUI_NATIVE_SAFE_SCROLL_PASS")
    }
}
