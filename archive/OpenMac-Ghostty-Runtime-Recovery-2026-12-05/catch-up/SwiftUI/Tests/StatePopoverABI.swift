import SwiftUI
import PackedAppKit

@MainActor
private struct NestedPopover: View {
    @State var shown = false
    var body: some View {
        VStack {
            Text("Runner").popoverCore(isPresented: $shown, attachmentAnchor: .rect(.bounds),
                arrowEdges: [.bottom, .trailing], isDetachable: true) { Text("Opened") }
        }
    }
}
@MainActor
@inline(never) private func bodyType<V: View>(_ input: V) -> Any.Type {
    _ = input.body
    return V.Body.self
}
@main
struct Test {
    @MainActor static func main() {
        precondition(MemoryLayout<State<Bool>>.size == 16)
        precondition(MemoryLayout<Binding<Bool>>.size == 17)
        precondition(MemoryLayout<Binding<Bool>>.stride == 24)
        var source = false
        let binding = Binding(get: { source }, set: { source = $0 })
        binding.wrappedValue = true
        precondition(source && binding.wrappedValue)
        let state = State(wrappedValue: false)
        state.projectedValue.wrappedValue = true
        precondition(state.wrappedValue)
        let original = NestedPopover()
        _ = bodyType(original)
        print("PD_SWIFTUI_STATE_POPOVER_ABI_PASS")
    }
}
