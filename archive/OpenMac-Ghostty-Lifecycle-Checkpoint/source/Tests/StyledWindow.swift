@_spi(Testing) import SwiftUI
import Foundation

@main struct StyledWindowProof {
    @MainActor static func main() {
        var content=AttributedString("A🧪 café")
        typealias Keys = AttributeScopes.SwiftUIAttributes
        let afterA=content.index(afterCharacter:content.startIndex)
        let afterEmoji=content.index(afterCharacter:afterA)
        content[afterA..<afterEmoji][Keys.ForegroundColorAttribute.self] = .red
        content[afterA..<afterEmoji][Keys.FontAttribute.self] = .system(size:27).bold()
        let text = Text(content)
        guard let window=PDWindow(title:"Attributed text fixture",width:440,height:160,rootView:text) else {
            preconditionFailure("AppKit did not create the test window")
        }
        precondition(window.isVisible && window.hasText("A🧪 café",at:0))
        let emojiStart=window.nativeStyle(atUTF16:1,label:0)
        let emojiSecond=window.nativeStyle(atUTF16:2,label:0)
        let outside=window.nativeStyle(atUTF16:3,label:0)
        print("Native UTF16 styles (emojiStart) (emojiSecond) (outside)")
        precondition(emojiStart==emojiSecond && emojiStart & 3 == 3 && Int(emojiStart >> 8)==27)
        precondition(Int(outside >> 8) != 27)
        window.rootView=Text(verbatim:"A🧪 café")
        precondition(Int(window.nativeStyle(atUTF16:1,label:0) >> 8) != 27)
        window.close()
        print("PD_SWIFTUI_ATTRIBUTED_TEXT_PASS styled native label, Unicode ranges, style reset on same-text update")
    }
}
