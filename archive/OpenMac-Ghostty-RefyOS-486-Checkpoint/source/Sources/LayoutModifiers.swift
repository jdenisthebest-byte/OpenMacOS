public import CoreGraphics
public import PackedAppKit

public struct _PaddingLayout:ViewModifier {
    public var edges:Edge.Set
    public var insets:EdgeInsets?
    public init(edges:Edge.Set = .all,insets:EdgeInsets?=nil) {self.edges=edges;self.insets=insets}
    public func body(content:Content)->some View {
        let inset=insets ?? .init(_all:12)
        return EdgesScope(base:content,insets:.init(top:edges.contains(.top) ? inset.top : .zero,
            leading:edges.contains(.leading) ? inset.leading : .zero,
            bottom:edges.contains(.bottom) ? inset.bottom : .zero,
            trailing:edges.contains(.trailing) ? inset.trailing : .zero))
    }
}

public struct _PositionLayout:ViewModifier {
    public var position:PackedAppKit.CGPoint
    public init(position:PackedAppKit.CGPoint){self.position=position}
    public func body(content:Content)->some View {
        AbsolutePositionScope(content:content,x:position.x.native,y:position.y.native)
    }
}
public extension View {
    func position(_ point:PackedAppKit.CGPoint)->some View {modifier(_PositionLayout(position:point))}
    func position(x:CoreGraphics.CGFloat=0,y:CoreGraphics.CGFloat=0)->some View {
        position(.init(x:x.native,y:y.native))
    }
}

@MainActor public enum _VariadicView {
    public protocol _ViewRoot {
        @MainActor func wrap<C:View>(_ content:C)->AnyView
    }
    public struct Tree<Root:_ViewRoot,Content:View>:View {
        public var root:Root
        public var content:Content
        public init(_ root:Root,@ViewBuilder content:()->Content) {
            self.root=root;self.content=content()
        }
        public var body:AnyView {root.wrap(content)}
    }
}
public struct _HStackLayout:_VariadicView._ViewRoot {
    public var alignment:VerticalAlignment
    public var spacing:CoreGraphics.CGFloat?
    public init(alignment:VerticalAlignment = .center,spacing:CoreGraphics.CGFloat?=nil) {
        self.alignment=alignment;self.spacing=spacing
    }
    @MainActor public func wrap<C:View>(_ content:C)->AnyView {
        AnyView(StackRenderer(content:content,vertical:false,gap:spacing?.native ?? 8,axis:alignment.kind))
    }
}
public struct _VStackLayout:_VariadicView._ViewRoot {
    public var alignment:HorizontalAlignment
    public var spacing:CoreGraphics.CGFloat?
    public init(alignment:HorizontalAlignment = .center,spacing:CoreGraphics.CGFloat?=nil) {
        self.alignment=alignment;self.spacing=spacing
    }
    @MainActor public func wrap<C:View>(_ content:C)->AnyView {
        AnyView(StackRenderer(content:content,vertical:true,gap:spacing?.native ?? 8,axis:alignment.kind))
    }
}
public struct _ZStackLayout:_VariadicView._ViewRoot {
    public var alignment:Alignment
    public init(alignment:Alignment = .center){self.alignment=alignment}
    @MainActor public func wrap<C:View>(_ content:C)->AnyView {AnyView(OverlayRenderer(content:content,alignment:alignment))}
}

public struct ZIndexTraitKey {
    public static var defaultValue:Double {0}
}
public extension View {
    func zIndex(_ value:Double)->some View {ZIndexScope(content:self,value:value)}
}
