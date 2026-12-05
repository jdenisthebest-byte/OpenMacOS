import PackedAppKit

public struct _TaskModifier:ViewModifier {
    public var priority:TaskPriority
    public var action:@MainActor @Sendable () async->Void
    public init(priority:TaskPriority = .userInitiated,action:@escaping @MainActor @Sendable () async->Void) {
        self.priority=priority;self.action=action
    }
    public func body(content:Content)->some View {
        TaskHost(node:AnyView(content),id:.init(true),priority:priority,action:action)
    }
}
public struct _TaskValueModifier<Value:Equatable>:ViewModifier {
    public var id:Value
    public var priority:TaskPriority
    public var action:@MainActor @Sendable () async->Void
    public init(id:Value,priority:TaskPriority = .userInitiated,action:@escaping @MainActor @Sendable () async->Void) {
        self.id=id;self.priority=priority;self.action=action
    }
    public func body(content:Content)->some View {
        ValueTaskHost(node:AnyView(content),id:id,priority:priority,action:action)
    }
}
@MainActor private struct TaskHost:NSViewRepresentable {
    let node:AnyView
    let id:AnyHashable
    let priority:TaskPriority
    let action:@MainActor @Sendable () async->Void
    final class Coordinator {
        var task:Task<Void,Never>?
        var active:AnyHashable?
        deinit {task?.cancel()}
    }
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeNSView(context:Context)->NSHostingView<AnyView> {NSHostingView(rootView:node)}
    func updateNSView(_ view:NSHostingView<AnyView>,context:Context) {
        view.rootView=node
        let c=context.coordinator
        guard c.active != id else {return}
        c.task?.cancel();c.active=id
        c.task=Task(priority:priority) {@MainActor in
            if !Task.isCancelled {await action()}
        }
    }
    static func dismantleNSView(_ view:NSHostingView<AnyView>,coordinator:Coordinator) {
        coordinator.task?.cancel();coordinator.task=nil;coordinator.active=nil
    }
}
@MainActor private struct ValueTaskHost<ID:Equatable>:NSViewRepresentable {
    let node:AnyView
    let id:ID
    let priority:TaskPriority
    let action:@MainActor @Sendable () async->Void
    final class Coordinator {
        var task:Task<Void,Never>?
        var id:ID?
        deinit {task?.cancel()}
    }
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeNSView(context:Context)->NSHostingView<AnyView> {NSHostingView(rootView:node)}
    func updateNSView(_ view:NSHostingView<AnyView>,context:Context) {
        view.rootView=node
        let c=context.coordinator
        guard c.id != id else {return}
        c.task?.cancel();c.id=id
        c.task=Task(priority:priority) {@MainActor in
            if !Task.isCancelled {await action()}
        }
    }
    static func dismantleNSView(_ view:NSHostingView<AnyView>,coordinator:Coordinator) {
        coordinator.task?.cancel();coordinator.task=nil;coordinator.id=nil
    }
}
public extension View {
    func task(priority:TaskPriority = .userInitiated, _ action:@escaping @MainActor @Sendable () async->Void)->some View {
        modifier(_TaskModifier(priority:priority,action:action))
    }
    func task<ID:Equatable>(id:ID,priority:TaskPriority = .userInitiated, _ action:@escaping @MainActor @Sendable () async->Void)->some View {
        modifier(_TaskValueModifier(id:id,priority:priority,action:action))
    }
}
