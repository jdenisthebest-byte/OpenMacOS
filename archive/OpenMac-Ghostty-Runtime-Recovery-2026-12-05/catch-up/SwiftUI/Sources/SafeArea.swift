@frozen public struct SafeAreaRegions:OptionSet,Sendable {
    public let rawValue:UInt
    public init(rawValue:UInt){self.rawValue=rawValue}
    public static var container:Self {.init(rawValue:1)}
    public static var keyboard:Self {.init(rawValue:2)}
    public static var all:Self {[.container,.keyboard]}
}
public struct _SafeAreaRegionsIgnoringLayout:ViewModifier {
    public let regions:SafeAreaRegions
    public let edges:Edge.Set
    public init(regions:SafeAreaRegions,edges:Edge.Set) {self.regions=regions;self.edges=edges}
    public func body(content:Content)->some View {SafeAreaScope(content:content,regions:regions,edges:edges)}
}
public extension View {
    func ignoresSafeArea(_ regions:SafeAreaRegions = .all,edges:Edge.Set = .all)->some View {
        modifier(_SafeAreaRegionsIgnoringLayout(regions:regions,edges:edges))
    }
}
