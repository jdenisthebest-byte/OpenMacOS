@frozen public struct SubmitTriggers:OptionSet,Sendable {
    public let rawValue:Int
    public init(rawValue:Int){self.rawValue=rawValue}
    public static var text:Self {.init(rawValue:1)}
    public static var search:Self {.init(rawValue:2)}
}
@MainActor enum SubmitScope {
    static var action:(()->Void)?
}
public extension View {
    func onSubmit(of triggers:SubmitTriggers = .text,_ action:@escaping ()->Void)->some View {
        SubmitModifierView(content:self,triggers:triggers,action:action)
    }
}
