@_spi(Testing) import SwiftUI
import PackedAppKit

@main struct Probe {
    @MainActor static func main() {
        let g=Gradient(colors:[.red,.blue])
        let scene=LinearGradient(gradient:g,startPoint:.init(x:0,y:0.5),endPoint:.init(x:1,y:0.5))
        let renderer=ImageRenderer(content:scene)
        renderer.proposedSize = .init(width:64,height:40)
        guard let image=renderer.cgImage else {fatalError("gradient capture")}
        let a=pd_sui_test_image_pixel(image,16,20),b=pd_sui_test_image_pixel(image,47,20)
        print("PD_GRADIENT left=\(a) right=\(b)")
        precondition(a>>24 > b>>24 && ((b>>8)&255)>((a>>8)&255) && (a&255)==255 && (b&255)==255)
        let host=NSHostingView(rootView:AnyView(EmptyView()))
        guard let win=pd_test_display_host(host) else {fatalError("window")}
        withAnimation(nil) { host.rootView=AnyView(Text("without motion").transition(.opacity)) }
        let disabled=host.nativeTransition()?.1 ?? -1
        host.rootView=AnyView(EmptyView())
        withAnimation(.linear(duration:0.3)) { host.rootView=AnyView(Text("with motion").transition(.opacity)) }
        let enabled=host.nativeTransition()?.1 ?? -1
        print("PD_ANIMATION_SELECTION disabled=\(disabled) enabled=\(enabled)")
        precondition(disabled==1 && enabled==0)
        host.rootView=AnyView(EmptyView());pd_test_close_host(win)
        print("PD_SWIFTUI_NATIVE_GRADIENT_ANIMATION_PASS")
    }
}
