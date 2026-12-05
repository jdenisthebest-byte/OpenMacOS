import CSwiftUIBackend
public import PackedAppKit

public enum TextAlignment:Hashable,Sendable {
    case leading,center,trailing
    var native:Int32 {
        switch self {case .leading:0;case .center:2;case .trailing:1}
    }
}
public extension Text {
    enum TruncationMode:Hashable,Sendable {
        case head,middle,tail
        var native:Int32 {switch self {case .head:3;case .middle:5;case .tail:4}}
    }
    init(_ key:LocalizedStringKey,tableName:String?=nil,bundle:NSBundle?=nil,comment:StaticString?=nil) {
        let text=key.key.withCString { str -> String in
            if let tableName {
                return tableName.withCString { pd_sui_localized(str,$0,bundle).map{String(cString:$0)} ?? key.key }
            }
            return pd_sui_localized(str,nil,bundle).map{String(cString:$0)} ?? key.key
        }
        self.init(verbatim:text)
    }
}
private enum AlignmentEnvironment:EnvironmentKey {static let defaultValue=TextAlignment.leading}
private enum TruncationEnvironment:EnvironmentKey {static let defaultValue=Text.TruncationMode.tail}
public extension EnvironmentValues {
    var multilineTextAlignment:TextAlignment {
        get {self[AlignmentEnvironment.self]}
        set {self[AlignmentEnvironment.self]=newValue}
    }
    var truncationMode:Text.TruncationMode {
        get {self[TruncationEnvironment.self]}
        set {self[TruncationEnvironment.self]=newValue}
    }
}
public extension View {
    func multilineTextAlignment(_ value:TextAlignment)->some View {
        environment(\.multilineTextAlignment,value)
    }
    func truncationMode(_ value:Text.TruncationMode)->some View {
        environment(\.truncationMode,value)
    }
}

private enum LineLimitEnvironment:EnvironmentKey {static var defaultValue:Int? {nil}}
private enum TintColorEnvironment:EnvironmentKey {static var defaultValue:Color? {nil}}
public extension EnvironmentValues {
    var lineLimit:Int? {
        get {self[LineLimitEnvironment.self]}
        set {self[LineLimitEnvironment.self]=newValue.map{max(1,min(4096,$0))}}
    }
    var tintColor:Color? {
        get {self[TintColorEnvironment.self]}
        set {self[TintColorEnvironment.self]=newValue}
    }
}
public extension View {
    func lineLimit(_ limit:Int?)->some View {environment(\.lineLimit,limit)}
    func tint(_ color:Color?)->some View {environment(\.tintColor,color)}
}
