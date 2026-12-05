public import PackedAppKit

public struct Image:View {
    public enum ResizingMode:Sendable {case stretch,tile}
    let cached:NSImage?
    var insets:EdgeInsets = .init()
    var sizing:Int32=0
    public init(nsImage:NSImage) {cached=nsImage}
    public init(_ name:String,bundle:NSBundle?=nil) {cached=name.withCString {pd_sui_load_image($0,bundle)}}
    public init(systemName:String) {cached=systemName.withCString {pd_sui_load_symbol($0)}}
    public func resizable(capInsets:EdgeInsets = .init(),resizingMode:ResizingMode = .stretch)->Image {
        var image=self
        image.sizing = resizingMode == .stretch ? 1 : 2
        image.insets=capInsets
        return image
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
