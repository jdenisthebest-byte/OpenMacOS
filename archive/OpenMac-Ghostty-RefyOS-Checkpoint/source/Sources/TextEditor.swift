import PackedAppKit

@MainActor public struct TextEditor:View {
    let text: Binding<String>
    public init(text:Binding<String>) {self.text=text}
    public var body: some View {AppKitEditor(text:text)}
}

@MainActor private struct AppKitEditor:NSViewRepresentable {
    let text:Binding<String>
    final class EditorState {
        var text:Binding<String>
        init(_ text:Binding<String>){self.text=text}
    }
    func makeCoordinator()->EditorState {EditorState(text)}
    func makeNSView(context:Context)->NSScrollView {
        pd_editor_new(Unmanaged.passUnretained(context.coordinator).toOpaque()) { ptr,bytes,count in
            MainActor.assumeIsolated {
                let holder=Unmanaged<EditorState>.fromOpaque(ptr).takeUnretainedValue()
                let text=String(decoding:UnsafeBufferPointer(start:bytes,count:count),as:UTF8.self)
                if holder.text.wrappedValue != text {holder.text.wrappedValue=text}
            }
        }
    }
    func updateNSView(_ editor:NSScrollView,context:Context) {
        context.coordinator.text=text
        var data=Array(text.wrappedValue.utf8)
        let length=data.count
        data.append(0)
        data.withUnsafeBufferPointer { p in pd_editor_set(editor,p.baseAddress!,length) }
    }
    static func dismantleNSView(_ editor:NSScrollView,coordinator:EditorState) {pd_editor_detach(editor)}
}
