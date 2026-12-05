import PackedAppKit

@MainActor struct CommandMenuRow {
    let title:String
    let action:(()->Void)?
}
@MainActor private struct CommandHost:NSViewRepresentable {
    let base:AnyView
    var items:(()->AnyView)?
    var tap:(()->Void)?
    var taps:Int32=1
    var exit:(()->Void)?
    var move:((MoveCommandDirection)->Void)?
    var help:String?
    @MainActor final class Holding {
        var child:NSHostingView<AnyView>?
        var rows:[CommandMenuRow]=[]
        var tap:(()->Void)?
        var exit:(()->Void)?
        var move:((MoveCommandDirection)->Void)?
        func invoke(_ kind:Int32,_ value:Int32)->Int32 {
            switch kind {
            case 0:
                guard let tap else{return 0};tap()
            case 1:
                guard let exit else{return 0};exit()
            case 2:
                guard let move else{return 0}
                switch value {case 0:move(.up);case 1:move(.down);case 2:move(.left);case 3:move(.right);default:return 0}
            case 3:
                guard rows.indices.contains(Int(value)),let action=rows[Int(value)].action else {return 0}
                action()
            default:return 0
            }
            return 1
        }
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSView {pd_sui_interaction_create()}
    func updateNSView(_ view:NSView,context:Context) {
        let state=context.coordinator
        if let child=state.child {child.rootView=base}
        else {state.child=NSHostingView(rootView:base)}
        pd_sui_interaction_attach(view,state.child)
        state.tap=tap;state.exit=exit;state.move=move
        state.rows=items.map{commandEntries($0())} ?? []
        let flags:Int32=(tap != nil ? 1 : 0)|(exit != nil ? 2 : 0)|(move != nil ? 4 : 0)
        pd_sui_interaction_command(view,Unmanaged.passUnretained(state).toOpaque(),{raw,kind,value in
            MainActor.assumeIsolated {Unmanaged<Holding>.fromOpaque(raw).takeUnretainedValue().invoke(kind,value)}
        },flags,taps)
        pd_sui_interaction_menu_begin(view,state.rows.isEmpty ? 0 : 1)
        for (i,row) in state.rows.enumerated() {
            row.title.withCString {pd_sui_interaction_menu_add(view,$0,Int32(i),row.action==nil ? 0 : 1)}
        }
        if let help {help.withCString {pd_sui_interaction_help(view,$0)}}
        else {pd_sui_interaction_help(view,nil)}
    }
    static func dismantleNSView(_ view:NSView,coordinator:Holding) {
        pd_sui_interaction_command(view,nil,nil,0,0);pd_sui_interaction_menu_begin(view,0)
        pd_sui_interaction_attach(view,nil);coordinator.child=nil;coordinator.rows=[]
    }
}
@MainActor private struct MonospacedScope:View {
    let base:AnyView
    let active:Bool
    @Environment(\.font) private var font
    var body:some View {base.font(active ? (font ?? .body).monospaced() : font)}
}
public extension View {
    func monospaced(_ active:Bool=true)->some View {MonospacedScope(base:AnyView(self),active:active)}
    func contextMenu<MenuItems:View>(@ViewBuilder menuItems:()->MenuItems)->some View {
        let menu=AnyView(menuItems())
        return CommandHost(base:AnyView(self),items:{menu})
    }
    func onTapGesture(count:Int=1,perform action:@escaping ()->Void)->some View {
        CommandHost(base:AnyView(self),tap:action,taps:Int32(max(1,min(20,count))))
    }
    func onExitCommand(perform action:(()->Void)?)->some View {CommandHost(base:AnyView(self),exit:action)}
    func onMoveCommand(perform action:((MoveCommandDirection)->Void)?)->some View {CommandHost(base:AnyView(self),move:action)}
    func help(_ text:LocalizedStringKey)->some View {CommandHost(base:AnyView(self),help:text.key)}
    func help<S:StringProtocol>(_ text:S)->some View {CommandHost(base:AnyView(self),help:String(text))}
    func keyboardShortcut(_ shortcut:KeyboardShortcut)->some View {KeyboardScope(content:self,shortcut:shortcut)}
    func highPriorityGesture<T:Gesture>(_ gesture:T,including mask:GestureMask = .all)->some View {
        self.gesture(gesture,including:mask)
    }
}
