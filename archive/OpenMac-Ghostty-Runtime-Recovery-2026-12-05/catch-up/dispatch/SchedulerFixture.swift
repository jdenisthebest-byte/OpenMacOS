import PDDispatchC
import Dispatch
import Combine

@inline(never)
func queueRoundTrip<S: Scheduler>(_ queue: S) -> Bool {
    let first = dispatch_semaphore_create(0)
    let second = dispatch_semaphore_create(0)
    let fired = dispatch_semaphore_create(0)
    let start = queue.now
    let after = start.advanced(by: .milliseconds(15))
    guard start.distance(to: after) == .milliseconds(15) else { return false }
    queue.schedule(options: nil) { dispatch_semaphore_signal(first) }
    queue.schedule(after: after, tolerance: .zero, options: nil) { dispatch_semaphore_signal(second) }
    let timer = queue.schedule(after: after, interval: .milliseconds(20), tolerance: .milliseconds(2),
                               options: nil) { dispatch_semaphore_signal(fired) }
    func wait(_ event: dispatch_semaphore_t, _ ns: Int64) -> Int {
        dispatch_semaphore_wait(event, dispatch_time(0,ns))
    }
    let success = wait(first, 1_000_000_000) == 0 && wait(second, 1_000_000_000) == 0 &&
        wait(fired, 1_000_000_000) == 0
    timer.cancel()
    return success
}
let queue = dispatch_queue_create("org.openmac.dispatch.fixture", nil)
let ok = queueRoundTrip(queue)
print(ok ? "PD_DISPATCH_SCHEDULER_PASS" : "PD_DISPATCH_SCHEDULER_FAIL")
if !ok { pd_fixture_failure() }
