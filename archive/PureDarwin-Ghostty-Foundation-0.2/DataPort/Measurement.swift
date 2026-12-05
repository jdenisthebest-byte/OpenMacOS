public import _FoundationCShims

public struct Measurement<UnitType:NSUnit> {
    public var value:Double
    public let unit:UnitType
    public init(value:Double,unit:UnitType) {self.value=value;self.unit=unit}
}
extension Measurement where UnitType==NSUnitDuration {
    public func converted(to other:NSUnitDuration)->Self {
        let source=unit.pd_secondsPerUnit(), target=other.pd_secondsPerUnit()
        precondition(source>0 && target>0)
        return .init(value:value*source/target,unit:other)
    }
}
extension NSMeasurementFormatter {
    public func string<UnitType:NSUnit>(from measurement:Measurement<UnitType>) -> String {
        "\(measurement.value) \(String(cString:pd_unit_symbol(measurement.unit)))"
    }
}
