import SwiftUI
import PackedAppKit

@main struct Probe {
    @MainActor static func main() {
        let renderer=ImageRenderer(content:Rectangle().fill(Color(red:1,green:0,blue:0)))
        renderer.proposedSize = .init(width:64,height:40)
        renderer.scale=2
        guard let image=renderer.cgImage, renderer.nsImage != nil else {fatalError("bitmap allocation")}
        let pixel=pd_sui_test_image_pixel(image,64,40)
        print("PD_IMAGE_RENDER_PIXEL rgba=\(pixel)")
        precondition(CGImageGetWidth(image)==128 && CGImageGetHeight(image)==80)
        precondition((pixel>>24)>235 && ((pixel>>16)&255)<20 && (pixel&255)>235)
        renderer.scale=0
        precondition(renderer.cgImage==nil)
        print("PD_SWIFTUI_IMAGE_RENDERER_NATIVE_PASS")
    }
}
