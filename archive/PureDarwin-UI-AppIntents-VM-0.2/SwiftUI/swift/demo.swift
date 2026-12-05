
@main
struct Demo {
    static func main() {
        let view = PDView.vStack {
            PDView.text("Enter text, then select Update")
            PDView.hStack {
                PDView.textField(initial: "")
                PDView.submitButton("Update")
            }
            PDView.submittedValue
        }
        _ = view.runWindow(titled: "PureDarwin source UI")
    }
}
