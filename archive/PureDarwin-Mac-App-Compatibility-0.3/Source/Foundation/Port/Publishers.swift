/* SPDX-License-Identifier: MPL-2.0 */
public import _FoundationCShims
public import Combine

private final class PDPublisherLock {
    let mutex = pd_pub_lock_create()
    deinit { pd_pub_lock_destroy(mutex) }
    func withLock<R>(_ action: () -> R) -> R {
        pd_pub_lock_enter(mutex)
        defer { pd_pub_lock_leave(mutex) }
        return action()
    }
}

extension NSNotificationCenter {
    public struct Publisher: Combine.Publisher, Equatable {
        public typealias Output = Notification
        public typealias Failure = Never
        public let center: NSNotificationCenter
        public let name: NSNotificationName
        public let object: AnyObject?
        public init(center: NSNotificationCenter, name: NSNotificationName, object: AnyObject? = nil) {
            self.center = center; self.name = name; self.object = object
        }
        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.center === rhs.center && pd_pub_notification_equal(lhs.name, rhs.name) != 0 && lhs.object === rhs.object
        }
        public func receive<S: Subscriber>(subscriber: S) where S.Input == Notification, S.Failure == Never {
            let subscription = PDNotificationSubscription(center, name, object, subscriber)
            subscription.start()
            subscriber.receive(subscription: subscription)
        }
    }
    public func publisher(for name: NSNotificationName, object: AnyObject? = nil) -> Publisher {
        .init(center: self, name: name, object: object)
    }
}

private final class PDNotificationSubscription<S: Subscriber>: Subscription where S.Input == Notification, S.Failure == Never {
    private let lock = PDPublisherLock()
    private let center: NSNotificationCenter
    private let name: NSNotificationName
    private let sender: AnyObject?
    private var observer: NSObject?
    private var downstream: S?
    private var demand: Subscribers.Demand = .none

    init(_ center: NSNotificationCenter, _ name: NSNotificationName, _ sender: AnyObject?, _ downstream: S) {
        self.center = center; self.name = name; self.sender = sender; self.downstream = downstream
    }
    func start() {
        let token = pd_pub_notification_observe(center, name, sender) { [weak self] note in
            self?.offer(note)
        }
        lock.withLock { observer = token }
    }
    private func offer(_ note: NSNotification) {
        lock.withLock {
            guard let current = downstream, demand > .none else { return }
            demand -= 1
            let extra = current.receive(Notification._unconditionallyBridgeFromObjectiveC(note))
            if downstream != nil { demand += extra }
        }
    }
    func request(_ delta: Subscribers.Demand) {
        lock.withLock { if downstream != nil { demand += delta } }
    }
    func cancel() {
        let token = lock.withLock {
            downstream = nil
            demand = .none
            let old = observer
            observer = nil
            return old
        }
        if let token { pd_pub_notification_remove(center, token) }
    }
    deinit { cancel() }
}

extension NSRunLoop {
    public struct SchedulerOptions {
        public init() {}
    }
}

extension NSTimer {
    public static func publish(every interval: TimeInterval, tolerance: TimeInterval? = nil,
                               on runLoop: NSRunLoop, in mode: NSRunLoopMode,
                               options: NSRunLoop.SchedulerOptions? = nil) -> TimerPublisher {
        .init(interval: interval, tolerance: tolerance, runLoop: runLoop, mode: mode, options: options)
    }

    public final class TimerPublisher: ConnectablePublisher {
        public typealias Output = Date
        public typealias Failure = Never
        public let interval: TimeInterval
        public let tolerance: TimeInterval?
        public let runLoop: NSRunLoop
        public let mode: NSRunLoopMode
        public let options: NSRunLoop.SchedulerOptions?
        private let lock = PDPublisherLock()
        private var sides: [CombineIdentifier: (Date) -> Void] = [:]
        private var connectionCount = 0
        private var connectionGeneration: UInt64 = 0
        private var handle: UnsafeMutableRawPointer?

        public init(interval: TimeInterval, tolerance: TimeInterval? = nil, runLoop: NSRunLoop,
                    mode: NSRunLoopMode, options: NSRunLoop.SchedulerOptions? = nil) {
            self.interval = interval; self.tolerance = tolerance; self.runLoop = runLoop
            self.mode = mode; self.options = options
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Date, S.Failure == Never {
            let subscription = PDTimerSubscription(self, subscriber)
            lock.withLock { sides[subscription.combineIdentifier] = subscription.offer }
            subscriber.receive(subscription: subscription)
        }

        public func connect() -> any Cancellable {
            lock.withLock {
                guard interval.isFinite, interval > 0 else { return AnyCancellable {} }
                if handle == nil {
                    let acceptedTolerance = tolerance.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0
                    connectionGeneration &+= 1
                    let generation = connectionGeneration
                    handle = pd_pub_timer_start(runLoop, mode, interval, acceptedTolerance) { [weak self] in
                        self?.fire(generation)
                    }
                    guard handle != nil else { return AnyCancellable {} }
                }
                connectionCount += 1
                return AnyCancellable { [self] in disconnectConnection() }
            }
        }

        private func fire(_ generation: UInt64) {
            let callbacks = lock.withLock {
                handle != nil && generation == connectionGeneration ? Array(sides.values) : []
            }
            let now = Date()
            for send in callbacks {
                guard lock.withLock({ handle != nil && generation == connectionGeneration }) else { break }
                send(now)
            }
        }

        private func disconnectConnection() {
            let toCancel = lock.withLock {
                guard connectionCount > 0 else { return nil as UnsafeMutableRawPointer? }
                connectionCount -= 1
                guard connectionCount == 0 else { return nil }
                let old = handle
                handle = nil
                return old
            }
            if let toCancel { pd_pub_timer_cancel(toCancel) }
        }
        fileprivate func remove(_ id: CombineIdentifier) {
            _ = lock.withLock { sides.removeValue(forKey: id) }
        }
        deinit { if let handle { pd_pub_timer_cancel(handle) } }
    }
}

private final class PDTimerSubscription<S: Subscriber>: Subscription where S.Input == Date, S.Failure == Never {
    private let lock = PDPublisherLock()
    private weak var source: NSTimer.TimerPublisher?
    private var downstream: S?
    private var demand: Subscribers.Demand = .none
    init(_ source: NSTimer.TimerPublisher, _ downstream: S) { self.source = source; self.downstream = downstream }
    func request(_ additional: Subscribers.Demand) { lock.withLock { if downstream != nil { demand += additional } } }
    func offer(_ date: Date) {
        lock.withLock {
            guard let target = downstream, demand > .none else { return }
            demand -= 1
            let extra = target.receive(date)
            if downstream != nil { demand += extra }
        }
    }
    func cancel() {
        lock.withLock { downstream = nil; demand = .none }
        source?.remove(combineIdentifier)
    }
}
