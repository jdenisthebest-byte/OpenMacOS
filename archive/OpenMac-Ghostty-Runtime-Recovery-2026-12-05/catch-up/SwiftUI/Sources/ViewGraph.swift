public import PackedAppKit
public import CoreGraphics

public struct _GraphValue<Value> {
    public let value:Value
    public init(_ value:Value){self.value=value}
}
public struct _ViewInputs {
    public var proposal:ProposedViewSize
    public var platformView:Bool
    public init(proposal:ProposedViewSize = .init(width:nil,height:nil),platformView:Bool=false) {
        self.proposal=proposal;self.platformView=platformView
    }
}
public struct _ViewListInputs {
    public var base:_ViewInputs
    public init(base:_ViewInputs = .init()){self.base=base}
}
public struct _ViewListCountInputs {
    public init(){}
}
public struct _ViewOutputs {
    public let view:AnyView
    public let inputs:_ViewInputs
    public init(view:AnyView,inputs:_ViewInputs){self.view=view;self.inputs=inputs}
}
public struct _ViewListOutputs {
    public let elements:[_ViewOutputs]
    public init(_ elements:[_ViewOutputs]){self.elements=elements}
}
public struct _ProposedSize {
    public var width:CoreGraphics.CGFloat?
    public var height:CoreGraphics.CGFloat?
    public init(width:CoreGraphics.CGFloat?,height:CoreGraphics.CGFloat?) {self.width=width;self.height=height}
}
public struct _LayoutTraits {
    public var measured:PackedAppKit.CGSize?
    public init(measured:PackedAppKit.CGSize?=nil) {self.measured=measured}
}
public indirect enum _IdentifiedViewTree {
    case empty
    case identified(ObjectIdentifier)
    case group([_IdentifiedViewTree])
    public init(identifier:ObjectIdentifier?=nil) {
        self=identifier.map(Self.identified) ?? .empty
    }
}
@frozen public struct _PlatformViewRepresentableLayoutOptions:OptionSet,Sendable {
    public let rawValue:UInt
    public init(rawValue:UInt){self.rawValue=rawValue}
    public static var invalidatesSizeOnConstraintChanges:Self {.init(rawValue:1)}
}
public extension View {
    static func _makeView(view:_GraphValue<Self>,inputs:_ViewInputs)->_ViewOutputs {
        .init(view:AnyView(view.value),inputs:inputs)
    }
    static func _makeViewList(view:_GraphValue<Self>,inputs:_ViewListInputs)->_ViewListOutputs {
        .init([_makeView(view:view,inputs:inputs.base)])
    }
    static func _viewListCount(inputs:_ViewListCountInputs)->Int? {nil}
}
