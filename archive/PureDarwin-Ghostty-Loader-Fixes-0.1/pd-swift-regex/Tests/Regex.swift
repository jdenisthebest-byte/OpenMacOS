import _StringProcessing
@main struct RegexProbe {
    static func main() throws {
        let literal = /[A-Z]{2}[0-9]+/
        precondition("prefix AB42 suffix".contains(literal))
        precondition(!"prefix ab42 suffix".contains(literal))
        let unicode = try Regex(#"^\p{L}+\s\p{L}+$"#)
        precondition("café 世界".contains(unicode))
        precondition(!"café 42".contains(unicode))
        print("PD_SWIFT_REGEX_PASS compiler-literal dynamic-regex unicode")
    }
}
