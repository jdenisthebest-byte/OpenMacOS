public import PackedAppKit

@frozen public struct Image:View {
    public enum ResizingMode:Sendable {case stretch,tile}
    @usableFromInline final class Rendering {
        let native:NSImage?
        let insets:EdgeInsets
        let sizing:Int32
        init(_ native:NSImage?,insets:EdgeInsets = .init(),sizing:Int32=0) {
            self.native=native;self.insets=insets;self.sizing=sizing
        }
    }
    private let rendering:Rendering
    var cached:NSImage? {rendering.native}
    var insets:EdgeInsets {rendering.insets}
    var sizing:Int32 {rendering.sizing}
    private init(rendering:Rendering) {self.rendering=rendering}
    public init(nsImage:NSImage) {rendering=Rendering(nsImage)}
    public init(_ name:String,bundle:NSBundle?=nil) {rendering=Rendering(name.withCString {pd_sui_load_image($0,bundle)})}
    public init(systemName:String) {rendering=Rendering(systemName.withCString {pd_sui_load_symbol($0)})}
    public func resizable(capInsets:EdgeInsets = .init(),resizingMode:ResizingMode = .stretch)->Image {
        Image(rendering:Rendering(cached,insets:capInsets,sizing:resizingMode == .stretch ? 1 : 2))
    }
    public var body:some View {NativeImage(image:self)}
}
@MainActor private struct NativeImage:NSViewRepresentable {
    let image:Image
    func makeNSView(context:Context)->NSView {pd_sui_image_view()}
    func updateNSView(_ view:NSView,context:Context) {
        let e=image.insets
        pd_sui_image_configure(view,image.cached,image.sizing,e.top.native,e.leading.native,e.bottom.native,e.trailing.native)
    }
}
public struct Label<Title:View,Icon:View>:View {
    let title:Title
    let icon:Icon
    public init(@ViewBuilder title:()->Title,@ViewBuilder icon:()->Icon) {
        self.title=title();self.icon=icon()
    }
    public var body:some View {HStack {icon;title}}
}
public extension Label where Title==Text,Icon==Image {
    init(_ title:LocalizedStringKey,systemImage:String) {
        self.init {Text(verbatim:title.key)} icon:{Image(systemName:systemImage)}
    }
}
