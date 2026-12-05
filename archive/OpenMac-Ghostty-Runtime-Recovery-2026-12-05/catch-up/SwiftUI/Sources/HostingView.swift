import Foundation
public import _FoundationCShims
public import PackedAppKit

@MainActor open class NSHostingView<Content:View>:NSView {
    private var renderer:PDWindow<Content>?
    open var rootView:Content {didSet {renderer?.rootView=rootView}}
    public init(rootView:Content) {
        self.rootView=rootView
        super.init()
        renderer=PDWindow(embeddingIn:self,rootView:rootView)
    }
    public init?(coder:NSCoder,rootView:Content) {
        self.rootView=rootView
        super.init(coder:coder)
        renderer=PDWindow(embeddingIn:self,rootView:rootView)
    }
    open override func setFrameSize(_ newSize:CGSize) {
        super.setFrameSize(newSize)
        renderer?.resizeEmbedded(width:newSize.width.native,height:newSize.height.native)
    }
    func scrollFrame(_ id:AnyHashable)->Rect? {renderer?.scrollFrame(id)}
    func estimatedDocumentSize()->(width:Double,height:Double) {
        renderer?.preferredDocumentSize() ?? (0,0)
    }
    @_spi(Testing) public func nativeTransition()->(Double,Double)? {renderer?.testTransition()}
    @_spi(Testing) public func nativeText(_ text:String,at index:Int32)->Bool {
        renderer?.hasText(text,at:index) ?? false
    }
}
