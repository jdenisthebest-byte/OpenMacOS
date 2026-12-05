let includeHeading = true
let tree = PDView.vStack {
    if includeHeading {
        PDView.text("Enter text")
    }
    PDView.hStack {
        PDView.textField(initial: "café")
        PDView.submitButton("Update")
    }
    PDView.submittedValue
}
precondition(tree.runWindow(titled: "UI fixture", selfTest: true) == 0)
precondition(tree.runWindow(titled: "invalid\0title", selfTest: true) == 64)
precondition(PDView.vertical([]).runWindow(titled: "empty", selfTest: true) == 64)
precondition(PDView.textField(initial: String(repeating: "é", count: 128))
    .runWindow(titled: "too long", selfTest: true) == 64)
