public import CoreGraphics
public import PackedAppKit

@MainActor public final class ImageRenderer<Content:View> {
    public var content:Content
    public var scale:CoreGraphics.CGFloat=1
    public var proposedSize:ProposedViewSize = .init(width:nil,height:nil)
    public init(content:Content){self.content=content}

    private func prepared()->(NSHostingView<Content>,Double,Double,Double)? {
        let host=NSHostingView(rootView:content)
        let ideal=host.estimatedDocumentSize()
        let w=proposedSize.width?.native ?? ideal.width
        let h=proposedSize.height?.native ?? ideal.height
        let s=scale.native
        guard w.isFinite,h.isFinite,s.isFinite,w>0,h>0,s>0,w*s<=4096,h*s<=4096 else {return nil}
        return (host,w,h,s)
    }
    public var nsImage:NSImage? {
        guard let (host,w,h,s)=prepared() else {return nil}
        return pd_sui_host_nsimage(host,w,h,s)
    }
    public var cgImage:PackedAppKit.CGImage? {
        guard let (host,w,h,s)=prepared() else {return nil}
        return pd_sui_host_cgimage(host,w,h,s)
    }
}
