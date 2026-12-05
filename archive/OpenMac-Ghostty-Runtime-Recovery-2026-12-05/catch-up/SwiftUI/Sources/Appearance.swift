import PackedAppKit

public struct _AppearanceActionModifier:ViewModifier {
    public var appear:(()->Void)?
    public var disappear:(()->Void)?
    public init(appear:(()->Void)?=nil,disappear:(()->Void)?=nil) {
        self.appear=appear;self.disappear=disappear
    }
    public func body(content:Content)->some View {
        AppearanceHost(base:AnyView(content),appear:appear,disappear:disappear)
    }
}
@MainActor private struct AppearanceHost:NSViewRepresentable {
    let base:AnyView
    let appear:(()->Void)?
    let disappear:(()->Void)?
    @MainActor final class Holding {
        weak var host:NSHostingView<AnyView>?
        var shown=false
        var appear:(()->Void)?
        var disappear:(()->Void)?
        var clock:TimelineTimer?
        lazy var tick=TimelineTickBox()
        func poll() {
            clock?.cancel()
            guard let host else {clock=nil;return}
            let visible=pd_sui_view_has_visible_window(host)==1
            if visible != shown {
                shown=visible
                if visible {appear?()} else {disappear?()}
            }
            if self.host != nil {
                clock=TimelineTimer(after:0.07,box:tick)
            } else {clock=nil}
        }
        func detach() {
            clock?.cancel();clock=nil;host=nil;tick.tick=nil
            let wasShown=shown,completion=disappear
            shown=false;appear=nil;disappear=nil
            if wasShown {Task { @MainActor in completion?() }}
        }
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSHostingView<AnyView> {NSHostingView(rootView:base)}
    func updateNSView(_ view:NSHostingView<AnyView>,context:Context) {
        let c=context.coordinator
        view.rootView=base;c.host=view;c.appear=appear;c.disappear=disappear
        if c.clock==nil {
            c.tick.tick={ [weak c] in c?.poll() }
            c.clock=TimelineTimer(after:0.01,box:c.tick)
        }
    }
    static func dismantleNSView(_ view:NSHostingView<AnyView>,coordinator:Holding) {coordinator.detach()}
}
public extension View {
    func onAppear(perform action:(()->Void)?=nil)->some View {modifier(_AppearanceActionModifier(appear:action))}
    func onDisappear(perform action:(()->Void)?=nil)->some View {modifier(_AppearanceActionModifier(disappear:action))}
}
