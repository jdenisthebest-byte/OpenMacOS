import CSwiftUIBackend

public protocol _FormatSpecifiable {
    func _pdDescription(specifier:String)->String
}
public extension LocalizedStringKey {
    struct StringInterpolation:StringInterpolationProtocol,Sendable {
        fileprivate var output:String
        public init(literalCapacity:Int,interpolationCount:Int) {
            output=""
            output.reserveCapacity(min(4096,max(0,literalCapacity)))
        }
        public mutating func appendLiteral(_ literal:String) {output += literal}
        public mutating func appendInterpolation<T>(_ value:T) {output += String(describing:value)}
        public mutating func appendInterpolation<T:_FormatSpecifiable>(_ value:T,specifier:String) {
            output += value._pdDescription(specifier:specifier)
        }
    }
    init(stringInterpolation:StringInterpolation) {self.init(stringInterpolation.output)}
}
private func radix(_ specifier:String)->Int {
    switch specifier.last {case "x","X":16;case "o":8;default:10}
}
private func padded(_ value:String,_ specifier:String)->String {
    guard specifier.hasPrefix("%0") else {return value}
    var width=0
    for c in specifier.utf8.dropFirst(2) {
        guard c>=48 && c<=57 else {break}
        width=min(128,width*10+Int(c-48))
    }
    let gap=max(0,width-value.utf8.count)
    if value.hasPrefix("-") {return "-"+String(repeating:"0",count:gap)+value.dropFirst()}
    return String(repeating:"0",count:gap)+value
}
private func numeric<T:BinaryInteger>(_ value:T,_ specifier:String)->String {
    padded(String(value,radix:radix(specifier),uppercase:specifier.last=="X"),specifier)
}
extension Int:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
extension Int32:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
extension Int64:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
extension UInt:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
extension UInt32:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
extension UInt64:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {numeric(self,specifier)}}
private func floating(_ value:Double,_ specifier:String)->String {
    let style:Int32
    switch specifier.last {case "f","F":style=1;case "e","E":style=2;default:style=0}
    var precision:Int32=6
    if let dot=specifier.firstIndex(of:".") {
        precision=0
        for c in specifier[specifier.index(after:dot)...].utf8 {
            guard c>=48 && c<=57 else {break}
            precision=min(18,precision*10+Int32(c-48))
        }
    }
    var buffer=[CChar](repeating:0,count:384)
    return buffer.withUnsafeMutableBufferPointer {out in
        guard let p=out.baseAddress else {return String(value)}
        let n=pdui_format_float(value,precision,style,p,out.count)
        guard n>=0 && n<out.count else {return String(value)}
        return padded(String(cString:p),specifier)
    }
}
extension Double:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {floating(self,specifier)}}
extension Float:_FormatSpecifiable {public func _pdDescription(specifier:String)->String {floating(Double(self),specifier)}}
