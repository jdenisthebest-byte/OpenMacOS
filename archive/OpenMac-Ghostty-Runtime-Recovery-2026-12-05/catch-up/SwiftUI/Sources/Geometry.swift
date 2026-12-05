public import CoreGraphics
public import PackedAppKit

public enum Edge: Int8,CaseIterable,Sendable {
    case top=0,leading=1,bottom=2,trailing=3
    @frozen public struct Set:OptionSet,Sendable {
        public let rawValue:Int8
        public init(rawValue:Int8){self.rawValue=rawValue}
        public init(_ edge:Edge){rawValue = 1<<edge.rawValue}
        public static let top=Self(.top)
        public static let leading=Self(.leading)
        public static let bottom=Self(.bottom)
        public static let trailing=Self(.trailing)
        public static let horizontal:Self=[.leading,.trailing]
        public static let vertical:Self=[.top,.bottom]
        public static let all:Self=[.horizontal,.vertical]
    }
}
public struct EdgeInsets:Equatable,Sendable {
    public var top, leading, bottom, trailing: CoreGraphics.CGFloat
    public init(top:CoreGraphics.CGFloat,leading:CoreGraphics.CGFloat,bottom:CoreGraphics.CGFloat,trailing:CoreGraphics.CGFloat) {
        self.top=top;self.leading=leading;self.bottom=bottom;self.trailing=trailing
    }
    public init(_all:CoreGraphics.CGFloat) {self.init(top:_all,leading:_all,bottom:_all,trailing:_all)}
    public init() {self.init(_all:.zero)}
}
public struct Alignment:Sendable {
    public let horizontal:HorizontalAlignment
    public let vertical:VerticalAlignment
    public init(horizontal:HorizontalAlignment,vertical:VerticalAlignment) {self.horizontal=horizontal;self.vertical=vertical}
    public static let center=Self(horizontal:.center,vertical:.center)
    public static let leading=Self(horizontal:.leading,vertical:.center)
    public static let trailing=Self(horizontal:.trailing,vertical:.center)
    public static let top=Self(horizontal:.center,vertical:.top)
    public static let bottom=Self(horizontal:.center,vertical:.bottom)
    public static let topLeading=Self(horizontal:.leading,vertical:.top)
    public static let topTrailing=Self(horizontal:.trailing,vertical:.top)
    public static let bottomLeading=Self(horizontal:.leading,vertical:.bottom)
    public static let bottomTrailing=Self(horizontal:.trailing,vertical:.bottom)
}
public struct GeometryProxy {
    public let size:PackedAppKit.CGSize
    init(width:Double,height:Double){size=PackedAppKit.CGSize(width:width,height:height)}
}
public struct _FrameLayout: ViewModifier {
    let width:CoreGraphics.CGFloat?
    let height:CoreGraphics.CGFloat?
    let alignment:Alignment
    public init(width:CoreGraphics.CGFloat?,height:CoreGraphics.CGFloat?,alignment:Alignment) {
        self.width=width;self.height=height;self.alignment=alignment
    }
    public func body(content:Content)->some View {
        FrameScope(content:content,lowerWidth:width?.native,idealWidth:width?.native,upperWidth:width?.native,
                   lowerHeight:height?.native,idealHeight:height?.native,upperHeight:height?.native,alignment:alignment)
    }
}
public struct _FlexFrameLayout:ViewModifier {
    let minWidth, idealWidth, maxWidth, minHeight, idealHeight, maxHeight:CoreGraphics.CGFloat?
    let alignment:Alignment
    public init(minWidth:CoreGraphics.CGFloat?,idealWidth:CoreGraphics.CGFloat?,maxWidth:CoreGraphics.CGFloat?,
                minHeight:CoreGraphics.CGFloat?,idealHeight:CoreGraphics.CGFloat?,maxHeight:CoreGraphics.CGFloat?,alignment:Alignment) {
        self.minWidth=minWidth;self.idealWidth=idealWidth;self.maxWidth=maxWidth
        self.minHeight=minHeight;self.idealHeight=idealHeight;self.maxHeight=maxHeight;self.alignment=alignment
    }
    public func body(content:Content)->some View {
        FrameScope(content:content,lowerWidth:minWidth?.native,idealWidth:idealWidth?.native,upperWidth:maxWidth?.native,
                   lowerHeight:minHeight?.native,idealHeight:idealHeight?.native,upperHeight:maxHeight?.native,alignment:alignment)
    }
}
public extension View {
    func frame(width:CoreGraphics.CGFloat?=nil,height:CoreGraphics.CGFloat?=nil,alignment:Alignment = .center)->some View {
        return modifier(_FrameLayout(width:width,height:height,alignment:alignment))
    }
    func frame(minWidth:CoreGraphics.CGFloat?=nil,idealWidth:CoreGraphics.CGFloat?=nil,maxWidth:CoreGraphics.CGFloat?=nil,
               minHeight:CoreGraphics.CGFloat?=nil,idealHeight:CoreGraphics.CGFloat?=nil,maxHeight:CoreGraphics.CGFloat?=nil,
               alignment:Alignment = .center)->some View {
        return modifier(_FlexFrameLayout(minWidth:minWidth,idealWidth:idealWidth,maxWidth:maxWidth,
                    minHeight:minHeight,idealHeight:idealHeight,maxHeight:maxHeight,alignment:alignment))
    }
    func padding(_ insets:EdgeInsets)->some View {EdgesScope(base:self,insets:insets)}
    func padding(_ edges:Edge.Set = .all,_ length:CoreGraphics.CGFloat?=nil)->some View {
        let value=length ?? 12
        return padding(.init(top:edges.contains(.top) ? value : .zero,
                             leading:edges.contains(.leading) ? value : .zero,
                             bottom:edges.contains(.bottom) ? value : .zero,
                             trailing:edges.contains(.trailing) ? value : .zero))
    }
}
