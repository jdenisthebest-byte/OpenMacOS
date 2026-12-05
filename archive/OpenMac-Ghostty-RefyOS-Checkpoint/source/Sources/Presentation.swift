import CSwiftUIBackend
public import Foundation

public struct DismissAction {
    private var action:@MainActor ()->Void
    @MainActor internal init(_ action:@escaping @MainActor ()->Void) {self.action=action}
    @MainActor public func callAsFunction() {action()}
}

public struct OpenURLAction {
    public struct Result {
        fileprivate enum Behavior {case handled,discarded,system(URL?)}
        fileprivate let behavior:Behavior
        public static var handled:Self {.init(behavior:.handled)}
        public static var discarded:Self {.init(behavior:.discarded)}
        public static var systemAction:Self {.init(behavior:.system(nil))}
        public static func systemAction(_ url:URL)->Self {.init(behavior:.system(url))}
    }
    private let handler:@MainActor (URL)->Result
    @MainActor public init(handler:@escaping @MainActor (URL)->Result) {self.handler=handler}
    @MainActor public func callAsFunction(_ url:URL) {callAsFunction(url,completion:{_ in})}
    @MainActor public func callAsFunction(_ url:URL,completion:@escaping (Bool)->Void) {
        switch handler(url).behavior {
        case .handled:completion(true)
        case .discarded:completion(false)
        case .system(let rewritten):
            let selected=rewritten ?? url
            completion(selected.absoluteString.withCString {pdui_open_url($0)==1})
        }
    }
}

private enum DismissEnvironment:EnvironmentKey {static var defaultValue:DismissAction? {nil}}
private enum OpenURLEnvironment:EnvironmentKey {static var defaultValue:OpenURLAction? {nil}}
public extension EnvironmentValues {
    @MainActor var dismiss:DismissAction {self[DismissEnvironment.self] ?? .init({})}
    @MainActor var openURL:OpenURLAction {
        get {self[OpenURLEnvironment.self] ?? .init(handler:{_ in .systemAction})}
        set {self[OpenURLEnvironment.self]=newValue}
    }
    @MainActor internal mutating func installDismiss(_ action:@escaping @MainActor ()->Void) {
        self[DismissEnvironment.self] = .init(action)
    }
}

public struct Link<Label:View>:View {
    let label:Label
    let destination:URL
    @Environment(\.openURL) private var openURL
    public init(destination:URL,@ViewBuilder label:()->Label) {
        self.destination=destination;self.label=label()
    }
    public var body:some View {Button(action:{openURL(destination)}) {label}}
}
