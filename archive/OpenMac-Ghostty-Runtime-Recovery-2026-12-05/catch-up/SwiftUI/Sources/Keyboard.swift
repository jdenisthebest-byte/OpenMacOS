@frozen public struct KeyEquivalent: Hashable,Sendable {
    public let character:Character
    public init(_ character:Character) {self.character=character}
    public static var upArrow:Self {.init("\u{F700}")}
    public static var downArrow:Self {.init("\u{F701}")}
    public static var leftArrow:Self {.init("\u{F702}")}
    public static var rightArrow:Self {.init("\u{F703}")}
    public static var delete:Self {.init("\u{7f}")}
    public static var deleteForward:Self {.init("\u{F728}")}
    public static var home:Self {.init("\u{F729}")}
    public static var end:Self {.init("\u{F72B}")}
    public static var pageUp:Self {.init("\u{F72C}")}
    public static var pageDown:Self {.init("\u{F72D}")}
    public static var escape:Self {.init("\u{1b}")}
    public static var tab:Self {.init("\t")}
    public static var `return`:Self {.init("\r")}
    public static var space:Self {.init(" ")}
}
@frozen public struct EventModifiers: OptionSet,Sendable {
    public let rawValue:Int
    public init(rawValue:Int) {self.rawValue=rawValue}
    public static var capsLock:Self {.init(rawValue:1<<16)}
    public static var shift:Self {.init(rawValue:1<<17)}
    public static var control:Self {.init(rawValue:1<<18)}
    public static var option:Self {.init(rawValue:1<<19)}
    public static var command:Self {.init(rawValue:1<<20)}
    public static var numericPad:Self {.init(rawValue:1<<21)}
}
public struct KeyboardShortcut: Equatable,Sendable {
    public let key:KeyEquivalent
    public let modifiers:EventModifiers
    public init(_ key:KeyEquivalent,modifiers:EventModifiers = .command) {
        self.key=key; self.modifiers=modifiers
    }
    public static var defaultAction:Self {.init(.return,modifiers:[])}
    public static var cancelAction:Self {.init(.escape,modifiers:[])}
}
public enum MoveCommandDirection: Hashable,Sendable {case up,down,left,right}

public extension View {
    func keyboardShortcut(_ key:KeyEquivalent,modifiers:EventModifiers = .command)->some View {
        KeyboardScope(content:self,shortcut:.init(key,modifiers:modifiers))
    }
    func keyboardShortcut(_ shortcut:KeyboardShortcut?)->some View {
        KeyboardScope(content:self,shortcut:shortcut)
    }
}
