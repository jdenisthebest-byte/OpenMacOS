internal import PDObservationPOSIX
internal final class _ManagedCriticalState<State>: @unchecked Sendable {
    private var value: State
    private let mutex: UnsafeMutableRawPointer
    var id:ObjectIdentifier {ObjectIdentifier(self)}
    init(_ value:State) {
        self.value = value
        guard let lock=pd_observation_mutex_create() else { fatalError("Cannot allocate Observation mutex") }
        mutex=lock
    }
    deinit { pd_observation_mutex_destroy(mutex) }
    func withCriticalRegion<T>(_ body:(inout State)throws->T) rethrows -> T {
        pd_observation_mutex_lock(mutex)
        defer {pd_observation_mutex_unlock(mutex)}
        return try body(&value)
    }
}
