import Observation

final class Model: Observable {
    private let registrar=ObservationRegistrar()
    private var first=0
    private var other=0
    var tracked:Int {
        get {registrar.access(self,keyPath:\.tracked);return first}
        set {registrar.withMutation(of:self,keyPath:\.tracked) {first=newValue}}
    }
    var ignored:Int {
        get {registrar.access(self,keyPath:\.ignored);return other}
        set {
            registrar.willSet(self,keyPath:\.ignored)
            other=newValue
            registrar.didSet(self,keyPath:\.ignored)
        }
    }
}
final class Hit: @unchecked Sendable { var seen=0 }
@main struct ObservationFixture {
    static func main() {
        let model=Model(), hit=Hit()
        let observed=withObservationTracking {model.tracked} onChange: {hit.seen += 1}
        precondition(observed==0)
        model.ignored=1
        precondition(hit.seen==0)
        model.tracked=7
        model.tracked=9
        precondition(hit.seen==1)
        let second=Hit()
        withObservationTracking {
            withObservationTracking { _=model.ignored } onChange: {}
        } onChange: {second.seen += 1}
        model.ignored=10
        precondition(second.seen==1)
        print("PD_SWIFT_OBSERVATION_PASS tracked mutation, distinct keys, one-shot, nested tracking")
    }
}
