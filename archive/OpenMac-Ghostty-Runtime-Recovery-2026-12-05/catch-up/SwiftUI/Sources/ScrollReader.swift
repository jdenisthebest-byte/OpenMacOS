@MainActor final class ScrollRegistry {
    var handlers:[ObjectIdentifier:(AnyHashable,UnitPoint?)->Bool]=[:]
    var order:[ObjectIdentifier]=[]
    func add(_ id:ObjectIdentifier,_ perform:@escaping (AnyHashable,UnitPoint?)->Bool) {
        if handlers[id]==nil {order.append(id)}
        handlers[id]=perform
    }
    func remove(_ id:ObjectIdentifier) {handlers.removeValue(forKey:id);order.removeAll{$0==id}}
    func seek(_ id:AnyHashable,anchor:UnitPoint?) {
        for key in order {if handlers[key]?(id,anchor)==true {return}}
    }
}
@MainActor enum ScrollReadScope {static var registry:ScrollRegistry?}
public struct ScrollViewProxy {
    fileprivate let registry:ScrollRegistry
    @MainActor public func scrollTo<ID:Hashable>(_ id:ID,anchor:UnitPoint?=nil) {
        registry.seek(AnyHashable(id),anchor:anchor)
    }
}
public struct ScrollViewReader<Content:View>:View {
    @State private var registry=ScrollRegistry()
    private let content:(ScrollViewProxy)->Content
    public init(@ViewBuilder content:@escaping (ScrollViewProxy)->Content) {self.content=content}
    public var body:some View {ScrollReaderScope(content:content(.init(registry:registry)),registry:registry)}
}
public struct IDView<Content:View,ID:Hashable>:View {
    let content:Content
    let id:ID
    public var body:some View {ScrollIDScope(content:content,identifier:AnyHashable(id))}
}
public extension View {
    func id<ID:Hashable>(_ id:ID)->some View {IDView(content:self,id:id)}
}
