import PackedAppKit

public struct ProgressView<Label: View, CurrentValueLabel: View>: View {
    private var fraction: Double?
    private var label: Label
    private var currentValueLabel: CurrentValueLabel

    public var body: some View {
        VStack(spacing:2) {
            label
            NativeProgress(fraction:fraction)
            currentValueLabel
        }
    }

    public init<V:BinaryFloatingPoint>(value:V?,total:V=1)
      where Label==EmptyView,CurrentValueLabel==EmptyView {
        label=EmptyView()
        currentValueLabel=EmptyView()
        fraction=value.map {
            let normalized=Double($0)/Double(total)
            return total>0 && normalized.isFinite ? min(1,max(0,normalized)) : 0
        }
    }
}

public extension ProgressView where CurrentValueLabel==EmptyView {
    init() where Label==EmptyView {
        label=EmptyView()
        currentValueLabel=EmptyView()
        fraction=nil
    }
}

@MainActor private struct NativeProgress: NSViewRepresentable {
    let fraction:Double?
    func makeNSView(context:Context)->NSView {pd_sui_progress_create()}
    func updateNSView(_ view:NSView,context:Context) {
        pd_sui_progress_set(view,fraction ?? 0,fraction == nil ? 0 : 1)
    }
    static func dismantleNSView(_ view:NSView,coordinator:()) {pd_sui_progress_stop(view)}
}

public struct _HiddenModifier: ViewModifier {
    public init(){}
    public func body(content:Content)->some View { HiddenLayout(content:content) }
}

public extension View {
    func hidden()->some View {modifier(_HiddenModifier())}
}
