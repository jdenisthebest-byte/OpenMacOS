@_spi(Testing) import SwiftUI

enum CaptionPrefix:EnvironmentKey {static var defaultValue:String {"Default"}}
extension EnvironmentValues {
    var captionPrefix:String {
        get{self[CaptionPrefix.self]}
        set{self[CaptionPrefix.self]=newValue}
    }
}
enum Trail:PreferenceKey {
    static var defaultValue:[String] {[]}
    static func reduce(value:inout [String],nextValue:()->[String]) {value+=nextValue()}
}
@MainActor final class Changes {var values:[[String]]=[]}
struct Caption:View {
    let word:String
    @Environment(\.captionPrefix) var prefix:String
    var body:some View {Text(prefix + " " + word)}
}
struct Page:View {
    let changes:Changes
    @State var more=true
    var body:some View {
        VStack {
            Caption(word:"A").preference(key:Trail.self,value:["A"])
            if more {
                Caption(word:"B").environment(\.captionPrefix,"Inner").preference(key:Trail.self,value:["B"])
            }
            Button("Toggle"){more.toggle()}
        }
        .environment(\.captionPrefix,"Outer")
        .font(.system(size:19))
        .onPreferenceChange(Trail.self){ changes.values.append($0) }
    }
}
@main struct ScopesProof {
    @MainActor static func main(){
        let changes=Changes()
        guard let ui=PDWindow(title:"Scope fixture",rootView:Page(changes:changes)) else {
            preconditionFailure("native window creation")
        }
        precondition(ui.hasText("Outer A",at:0) && ui.hasText("Inner B",at:1))
        precondition(ui.nativeStyle(atUTF16:0,label:0)>>8==19)
        precondition(changes.values==[["A","B"]])
        precondition(ui.click(2) && changes.values==[["A","B"],["A"]])
        precondition(ui.hasText("Toggle",at:1))
        precondition(ui.click(1) && changes.values==[["A","B"],["A"],["A","B"]])
        ui.close()
        print("PD_SWIFTUI_SCOPES_PASS isolated environment overrides, native font, ordered preferences, removals and update delivery")
    }
}
