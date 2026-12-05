internal import PDCMark
public import _FoundationCShims

public struct InlinePresentationIntent: OptionSet, Sendable, Codable, Hashable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let emphasized = Self(rawValue: 1 << 0)
    public static let stronglyEmphasized = Self(rawValue: 1 << 1)
    public static let code = Self(rawValue: 1 << 2)
    public static let softBreak = Self(rawValue: 1 << 4)
    public static let lineBreak = Self(rawValue: 1 << 5)
}
public struct PresentationIntent: Sendable, Codable, Hashable {
    public enum Kind: Sendable, Codable, Hashable {
        case paragraph, header(level: Int), orderedList, unorderedList, listItem(ordinal: Int), blockQuote
        case codeBlock(languageHint: String?)
    }
    public struct IntentType: Sendable, Codable, Hashable {
        public let kind: Kind
        public let identity: Int
        public init(kind: Kind, identity: Int) { self.kind = kind; self.identity = identity }
    }
    public let components: [IntentType]
    public init(_ kind: Kind, identity: Int, parent: Self? = nil) {
        self.components = [.init(kind: kind, identity: identity)] + (parent?.components ?? [])
    }
}
extension AttributeScopes.FoundationAttributes {
    public enum InlinePresentationIntentAttribute: CodableAttributedStringKey {
        public typealias Value = InlinePresentationIntent
        public static let name = "NSInlinePresentationIntent"
    }
    public enum PresentationIntentAttribute: CodableAttributedStringKey {
        public typealias Value = PresentationIntent
        public static let name = "NSPresentationIntent"
    }
}

extension AttributedString {
    public struct MarkdownParsingOptions: Sendable, Hashable {
        public enum InterpretedSyntax: Sendable, Hashable { case full, inlineOnly, inlineOnlyPreservingWhitespace }
        public enum FailurePolicy: Sendable, Hashable { case returnPartiallyParsedIfPossible, throwError }
        public var allowsExtendedAttributes: Bool
        public var interpretedSyntax: InterpretedSyntax
        public var failurePolicy: FailurePolicy
        public var languageCode: String?
        public init(allowsExtendedAttributes: Bool = false, interpretedSyntax: InterpretedSyntax = .full,
                    failurePolicy: FailurePolicy = .returnPartiallyParsedIfPossible, languageCode: String? = nil) {
            self.allowsExtendedAttributes = allowsExtendedAttributes
            self.interpretedSyntax = interpretedSyntax
            self.failurePolicy = failurePolicy
            self.languageCode = languageCode
        }
    }

    public enum MarkdownCompatibilityError: Error { case parseFailed, unsupportedOptions }
    private struct MarkdownContext {
        var traits: InlinePresentationIntent = []
        var block: PresentationIntent?
        var link: URL?
        var nextListItem = 1
    }

    public init(markdown: String, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        guard !options.allowsExtendedAttributes, options.interpretedSyntax != .inlineOnlyPreservingWhitespace else {
            throw MarkdownCompatibilityError.unsupportedOptions
        }
        let document = markdown.withCString { cmark_parse_document($0, markdown.utf8.count, CMARK_OPT_VALIDATE_UTF8) }
        guard let document else { throw MarkdownCompatibilityError.parseFailed }
        defer { cmark_node_free(document) }
        guard let iterator = cmark_iter_new(document) else { throw MarkdownCompatibilityError.parseFailed }
        defer { cmark_iter_free(iterator) }

        var result = AttributedString()
        var stack = [MarkdownContext()]
        var identity = 0
        var atBlockBoundary = false
        let full = options.interpretedSyntax == .full
        while true {
            let event = cmark_iter_next(iterator)
            if event == CMARK_EVENT_DONE { break }
            guard let node = cmark_iter_get_node(iterator) else { throw MarkdownCompatibilityError.parseFailed }
            let kind = cmark_node_get_type(node)
            switch kind {
            case CMARK_NODE_DOCUMENT: continue
            default: break
            }
            if event == CMARK_EVENT_EXIT {
                _ = stack.popLast()
                if kind == CMARK_NODE_PARAGRAPH || kind == CMARK_NODE_HEADING { atBlockBoundary = true }
                continue
            }
            var current = stack.last!
            var block: PresentationIntent.Kind?
            var fragment: String?
            var container = false
            switch kind {
            case CMARK_NODE_PARAGRAPH: block = .paragraph; container = true
            case CMARK_NODE_HEADING: block = .header(level: Int(cmark_node_get_heading_level(node))); container = true
            case CMARK_NODE_BLOCK_QUOTE: block = .blockQuote; container = true
            case CMARK_NODE_LIST:
                let ordered = cmark_node_get_list_type(node) == CMARK_ORDERED_LIST
                block = ordered ? .orderedList : .unorderedList
                current.nextListItem = ordered ? Int(cmark_node_get_list_start(node)) : 1
                container = true
            case CMARK_NODE_ITEM:
                block = .listItem(ordinal: current.nextListItem)
                stack[stack.count - 1].nextListItem += 1
                container = true
            case CMARK_NODE_EMPH: current.traits.insert(.emphasized); container = true
            case CMARK_NODE_STRONG: current.traits.insert(.stronglyEmphasized); container = true
            case CMARK_NODE_LINK:
                if let bytes = cmark_node_get_url(node) {
                    current.link = URL(string: String(cString: bytes), relativeTo: baseURL)
                }
                container = true
            case CMARK_NODE_IMAGE: container = true // alt text is visited as child text
            case CMARK_NODE_CODE:
                current.traits.insert(.code)
                fragment = cmark_node_get_literal(node).map { String(cString: $0) }
            case CMARK_NODE_CODE_BLOCK:
                block = .codeBlock(languageHint: cmark_node_get_fence_info(node).map { String(cString: $0) })
                fragment = cmark_node_get_literal(node).map { String(cString: $0) }
                if !result.characters.isEmpty { atBlockBoundary = true }
            case CMARK_NODE_TEXT:
                fragment = cmark_node_get_literal(node).map { String(cString: $0) }
            case CMARK_NODE_SOFTBREAK: current.traits.insert(.softBreak); fragment = full ? "\n" : " "
            case CMARK_NODE_LINEBREAK: current.traits.insert(.lineBreak); fragment = "\n"
            default: break // never interpret raw HTML
            }
            if full, let block {
                identity += 1
                current.block = PresentationIntent(block, identity: identity, parent: current.block)
            }
            if let fragment, !fragment.isEmpty {
                if atBlockBoundary && !result.characters.isEmpty { result.append(AttributedString(full ? "\n\n" : " ")) }
                atBlockBoundary = false
                var attributes = AttributeContainer()
                typealias Keys = AttributeScopes.FoundationAttributes
                if !current.traits.isEmpty { attributes[Keys.InlinePresentationIntentAttribute.self] = current.traits }
                if let block = current.block { attributes[Keys.PresentationIntentAttribute.self] = block }
                if let link = current.link { attributes[Keys.LinkAttribute.self] = link }
                if let language = options.languageCode { attributes[Keys.LanguageIdentifierAttribute.self] = language }
                result.append(AttributedString(fragment, attributes: attributes))
                if kind == CMARK_NODE_CODE_BLOCK { atBlockBoundary = true }
            }
            if container { stack.append(current) }
        }
        self = result
    }
}
