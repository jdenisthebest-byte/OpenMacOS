import CPDSwiftUI

/// Small opt-in source API over the PureDarwin AppKit renderer.
/// It does not use the Apple SwiftUI module, binary types, or dynamic libraries.
public indirect enum PDView {
    case text(String)
    case textField(initial: String)
    case submitButton(String)
    case submittedValue
    case vertical([PDView])
    case horizontal([PDView])

    public static func vStack(@PDViewBuilder _ contents: () -> [PDView]) -> PDView {
        .vertical(contents())
    }

    public static func hStack(@PDViewBuilder _ contents: () -> [PDView]) -> PDView {
        .horizontal(contents())
    }

    public func runWindow(titled title: String, selfTest: Bool = false) -> Int32 {
        var budget = 64
        guard !title.utf8.contains(0), valid(depth: 0, budget: &budget) else { return 64 }
        return title.withCString { name in
            withSpec { spec in
                withUnsafePointer(to: spec) { pd_appkit_run(name, $0, selfTest) }
            }
        }
    }

    private func valid(depth: Int, budget: inout Int) -> Bool {
        guard depth < 8, budget > 0 else { return false }
        budget -= 1
        switch self {
        case .text(let value), .submitButton(let value):
            return !value.utf8.contains(0)
        case .textField(let value):
            return value.utf8.count < Int(PD_VIEW_TEXT_CAP) && !value.utf8.contains(0)
        case .submittedValue:
            return true
        case .vertical(let children), .horizontal(let children):
            return !children.isEmpty && children.allSatisfy { $0.valid(depth: depth + 1, budget: &budget) }
        }
    }

    private func withSpec<Result>(_ body: (PDViewSpec) -> Result) -> Result {
        switch self {
        case .text(let value):
            return withTitle(value, kind: PD_LABEL, body)
        case .textField(let value):
            return withTitle(value, kind: PD_TEXT_FIELD, body)
        case .submitButton(let value):
            return withTitle(value, kind: PD_BUTTON, body)
        case .submittedValue:
            return withTitle("", kind: PD_OUTPUT, body)
        case .vertical(let nodes):
            return Self.withChildren(nodes, kind: PD_VSTACK, body)
        case .horizontal(let nodes):
            return Self.withChildren(nodes, kind: PD_HSTACK, body)
        }
    }

    private func withTitle<Result>(
        _ title: String, kind: PDViewKind, _ body: (PDViewSpec) -> Result
    ) -> Result {
        title.withCString { p in
            body(PDViewSpec(kind: kind, title: p, children: nil, childCount: 0))
        }
    }

    private static func withChildren<Result>(
        _ nodes: [PDView], kind: PDViewKind, _ body: (PDViewSpec) -> Result
    ) -> Result {
        func collect(_ i: Int, _ collected: [PDViewSpec]) -> Result {
            if i == nodes.count {
                return collected.withUnsafeBufferPointer {
                    body(PDViewSpec(kind: kind, title: nil,
                                    children: $0.baseAddress, childCount: $0.count))
                }
            }
            return nodes[i].withSpec { node in collect(i + 1, collected + [node]) }
        }
        // Nested calls keep each C string and child buffer alive until body returns.
        return collect(0, [])
    }
}

@resultBuilder
public enum PDViewBuilder {
    public static func buildBlock(_ contents: [PDView]...) -> [PDView] {
        contents.flatMap { $0 }
    }
    public static func buildExpression(_ view: PDView) -> [PDView] { [view] }
    public static func buildOptional(_ contents: [PDView]?) -> [PDView] { contents ?? [] }
    public static func buildEither(first contents: [PDView]) -> [PDView] { contents }
    public static func buildEither(second contents: [PDView]) -> [PDView] { contents }
}
