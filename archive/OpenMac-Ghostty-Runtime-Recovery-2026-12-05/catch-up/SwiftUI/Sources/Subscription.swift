public import Combine
import PackedAppKit

public struct SubscriptionView<P:Publisher,Content:View>:View where P.Failure==Never {
    private let publisher:P
    private let content:Content
    private let action:(P.Output)->Void
    public init(content:Content,publisher:P,action:@escaping (P.Output)->Void) {
        self.publisher=publisher;self.content=content;self.action=action
    }
    public var body:some View {SubscriptionHost(publisher:publisher,content:content,action:action)}
}
public extension View {
    func onReceive<P:Publisher>(_ publisher:P,perform action:@escaping (P.Output)->Void)
      -> SubscriptionView<P,Self> where P.Failure==Never {
        .init(content:self,publisher:publisher,action:action)
    }
}
// Combine 0.14 has no Swift concurrency annotations. Box the transferred
// output only at the framework boundary; all reads and callbacks happen on main.
private struct SendableDelivery<T>:@unchecked Sendable {let value:T}
@MainActor private struct SubscriptionHost<P:Publisher,Content:View>:NSViewRepresentable where P.Failure==Never {
    let publisher:P
    let content:Content
    let action:(P.Output)->Void
    @MainActor final class Holding {
        var subscription:AnyCancellable?
        var active=false
        var action:((P.Output)->Void)?
    }
    func makeCoordinator()->Holding {Holding()}
    func makeNSView(context:Context)->NSHostingView<Content> {NSHostingView(rootView:content)}
    func updateNSView(_ view:NSHostingView<Content>,context:Context) {
        let owner=context.coordinator
        owner.action=action
        view.rootView=content
        guard !owner.active else {return}
        owner.active=true
        owner.subscription=publisher.sink { [weak owner] value in
            let delivery=SendableDelivery(value:value)
            Task { @MainActor [weak owner] in
                guard let owner,owner.active else {return}
                owner.action?(delivery.value)
            }
        }
    }
    static func dismantleNSView(_ view:NSHostingView<Content>,coordinator:Holding) {
        coordinator.active=false
        coordinator.action=nil
        coordinator.subscription?.cancel()
        coordinator.subscription=nil
    }
}
