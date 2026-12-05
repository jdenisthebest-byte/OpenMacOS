import AppIntents
import Foundation

enum Theme: String, AppEnum {
    case dark, light
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Theme")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [.dark: "Dark", .light: "Light"]
}

struct Tab: AppEntity {
    let id: Int
    let title: String
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Tab")
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: title) }
    static var defaultQuery: TabQuery { TabQuery() }
}

struct TabQuery: EntityStringQuery, EnumerableEntityQuery {
    typealias Result = [Tab]
    typealias DefaultValue = Tab
    init() {}
    private var all: [Tab] { [Tab(id: 1, title: "Notes"), Tab(id: 2, title: "Terminal café")] }
    func entities(for identifiers: [Int]) async throws -> [Tab] {
        identifiers.compactMap { id in all.first { $0.id == id } }
    }
    func suggestedEntities() async throws -> [Tab] { all }
    func allEntities() async throws -> [Tab] { all }
    func entities(matching text: String) async throws -> [Tab] { all.filter { $0.title.split(separator: " ").contains { $0 == text } } }
}

struct SelectTab {
    @IntentParameter var title = "Terminal café"
    @IntentParameter var index: Int? = 2
    @EntityProperty var recent = true
}

struct ReadSelection: AppIntent {
    static let title:LocalizedStringResource = "Read selection"
    func perform() async throws -> IntentResultContainer<String, Never, Never, Never> { .result(value: "selected") }
}

struct ProtectedSelection: AppIntent {
    static let title:LocalizedStringResource = "Protected selection"
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    func perform() async throws -> IntentResultContainer<String, Never, Never, Never> {
        preconditionFailure("protected intent must not execute without an authentication backend")
    }
}

@main struct ExpandedProof {
    static func main() async throws {
        let label:LocalizedStringResource="Window \("café")"
        let rep=DisplayRepresentation(title:label,subtitle:"Reader")
        precondition(rep.title=="Window café" && rep.subtitle=="Reader" && Theme.dark.localizedStringResource.resolved()=="Dark")
        let noURL=IntentFile(filename:"a",bytes:[1,2])
        let nativeURL=URL(fileURLWithPath:"/tmp/a")
        let withURL=IntentFile(fileURL:nativeURL,filename:"a",bytes:[1,2])
        precondition(noURL.fileURL == nil && withURL.fileURL == nativeURL)
        print("PD_APPINTENTS_LOCALIZED_TITLE_DISPLAY_PASS")
        let last = EntityProperty<String>(title:"Last Command")
        let port = EntityProperty<Int?>(title:"Port")
        let theme = EntityProperty<Theme>(title:"Theme")
        precondition(last.resolvedValue==nil && port.wrappedValue==nil && theme.resolvedValue==nil)
        last.wrappedValue="terminal"
        port.wrappedValue=1234
        theme.wrappedValue = .light
        precondition(last.wrappedValue=="terminal" && last.localizedTitle?.resolved()=="Last Command" &&
          port.wrappedValue==1234 && theme.wrappedValue == .light)
        port.wrappedValue=nil
        precondition(port.wrappedValue==nil)
        print("PD_APPINTENTS_LOCALIZED_ENTITY_FIELDS_PASS")
        let source = SelectTab()
        precondition(source.$title.wrappedValue == source.title)
        source.title = "Editor"
        source.recent = false
        let titlePath: KeyPath<SelectTab, IntentParameter<String>> = \SelectTab.$title
        let summary: ParameterSummaryString<SelectTab> = "Open \(titlePath)"
        precondition(IntentParameterSummary(summary, table: "Actions").render(for: source) == "Open Editor")
        let indexPath: KeyPath<SelectTab, IntentParameter<Int?>> = \SelectTab.$index
        let dependency = IntentParameterDependency(indexPath)
        precondition(dependency.wrappedValue == nil)
        dependency.bind(source)
        precondition(dependency.wrappedValue?.index == 2)
        precondition(dependency.wrappedValue?.resolved(at: \SelectTab.title) == "Editor")
        source.index = nil
        precondition(dependency.wrappedValue?.resolved(at: \SelectTab.index) == nil)
        dependency.unbind()
        precondition(dependency.wrappedValue == nil && !source.recent)
        precondition(!InputConnectionBehavior.never.acceptsPreviousResult(automaticConnection: true))
        precondition(InputConnectionBehavior.connectToPreviousIntentResult.acceptsPreviousResult(automaticConnection: false))

        let options = String.IntentInputOptions(keyboardType: .asciiCapable, capitalizationType: .none,
            multiline: true, autocorrect: false, smartQuotes: false, smartDashes: false)
        precondition(options.keyboardType == .asciiCapable && options.multiline && !options.autocorrect)
        precondition(Bool.IntentDisplayName(trueName: "Pinned", falseName: "Unpinned").name(for: false) == "Unpinned")
        precondition(Theme.dark.caseDisplayRepresentation?.title == "Dark")
        precondition(Int.entityIdentifier(for: "02") == 2 && Int.entityIdentifier(for: "no") == nil)
        precondition(2.entityIdentifierString == "2")
        let query = Tab.defaultQuery
        let picks = try await query.entities(matching: "café")
        let all = try await query.allEntities()
        let offered = try await query.results()
        let display = try await query.displayRepresentations(for: [2, 404])
        let proposed = await query.defaultResult()
        precondition(picks.map(\.id) == [2] && all.count == 2 && offered.items.count == 2)
        precondition(display.count == 1 && display[2]?.title == "Terminal café" && proposed == nil)
        precondition(TabQuery.allowedExecutionTargets == .main)
        precondition(!TabQuery.persistentIdentifier.isEmpty)
        print("PD_SWIFT_APPINTENTS_PARAMETERS_AND_ENTITY_QUERIES_PASS")
        let result = try await performLocal(ReadSelection(), userActivated: true)
        precondition(result.value == "selected")
        do {
            _ = try await performLocal(ReadSelection(), userActivated: false)
            preconditionFailure("missing activation was accepted")
        } catch LocalIntentExecutionError.notUserActivated {}
        do {
            _ = try await performLocal(ProtectedSelection(), userActivated: true)
            preconditionFailure("missing authentication was accepted")
        } catch LocalIntentExecutionError.authenticationUnavailable {}
        print("PD_SWIFT_APPINTENTS_LOCAL_EXECUTION_PASS")
        let resolvers = Array(Theme.defaultResolverSpecification)
        guard resolvers.count == 1, let resolver = resolvers.first as? LocalRawEnumResolver<Theme> else {
            preconditionFailure("wrong local AppEnum resolver")
        }
        let approved = IntentParameterContext<Theme>(userActivated: true)
        let denied = IntentParameterContext<Theme>(userActivated: false)
        let valid = try await resolver.resolve(from: "dark", context: approved)
        let invalid = try await resolver.resolve(from: "missing", context: approved)
        let rejected = try await resolver.resolve(from: "light", context: denied)
        precondition(valid == .dark && invalid == nil && rejected == nil)
        print("PD_SWIFT_APPINTENTS_ENUM_RESOLVER_PASS")
    }
}
