import Foundation
public import PDNetworkBridge

public struct NWInterface: Hashable, Sendable {
    public enum InterfaceType: Sendable { case wifi, wiredEthernet, cellular, loopback, other }
    public let name: String
    public let index: Int
    public let type: InterfaceType
}

public struct NWPath: Equatable, Sendable {
    public enum Status: Sendable { case satisfied, unsatisfied, requiresConnection }
    public let status: Status
    public let isExpensive: Bool
    public let isConstrained: Bool
    public let availableInterfaces: [NWInterface]
    public func usesInterfaceType(_ type: NWInterface.InterfaceType) -> Bool {
        availableInterfaces.contains { $0.type == type }
    }
}

private final class PathMonitorContext {
    weak var monitor: NWPathMonitor?
    init(_ monitor: NWPathMonitor) { self.monitor = monitor }
}

public final class NWPathMonitor: @unchecked Sendable {
    private let lock = NSLock()!
    private var source: UnsafeMutableRawPointer?
    private var stopped = false
    private var lastPath: NWPath?
    private var handler: ((NWPath) -> Void)?
    private let required: NWInterface.InterfaceType?

    public init() { required = nil }
    public init(requiredInterfaceType: NWInterface.InterfaceType) { required = requiredInterfaceType }

    public var pathUpdateHandler: ((NWPath) -> Void)? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return handler
        }
        set {
            lock.lock()
            handler = newValue
            lock.unlock()
        }
    }

    public var currentPath: NWPath {
        lock.lock()
        defer { lock.unlock() }
        return lastPath ?? NWPath(status: .unsatisfied, isExpensive: false,
             isConstrained: false, availableInterfaces: [])
    }

    public func start(queue: OS_dispatch_queue) {
        lock.lock()
        defer { lock.unlock() }
        guard source == nil, !stopped else { return }
        let context = Unmanaged.passRetained(PathMonitorContext(self))
        source = pd_start_path_monitor(queue, context.toOpaque(), { raw in
            guard let raw else { return }
            Unmanaged<PathMonitorContext>.fromOpaque(raw).takeUnretainedValue().monitor?.tick()
        }, { raw in
            if let raw { Unmanaged<PathMonitorContext>.fromOpaque(raw).release() }
        })
        if source == nil { context.release() }
    }

    public func cancel() {
        lock.lock()
        let active = source
        source = nil
        stopped = true
        lock.unlock()
        pd_cancel_path_monitor(active)
    }
    deinit { cancel() }

    private func tick() {
        let kinds: [NWInterface.InterfaceType] = [.wifi, .wiredEthernet, .cellular, .loopback, .other]
        var records = [PDInterfaceInfo](repeating: PDInterfaceInfo(), count: 64)
        let count = records.withUnsafeMutableBufferPointer { pd_read_interfaces($0.baseAddress, $0.count) }
        var interfaces = [NWInterface]()
        var active = [NWInterface.InterfaceType]()
        for var record in records.prefix(count) {
            let type = kinds[Int(record.type)]
            if let required, type != required { continue }
            let name = withUnsafeBytes(of: &record.name) { raw in
                String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
            }
            interfaces.append(NWInterface(name: name, index: Int(record.index), type: type))
            if record.address != 0 { active.append(type) }
        }
        interfaces.sort { $0.index < $1.index }
        let path = NWPath(status: active.isEmpty ? .unsatisfied : .satisfied,
            isExpensive: !active.isEmpty && active.allSatisfy { $0 == .cellular },
            isConstrained: false, availableInterfaces: interfaces)
        lock.lock()
        let callback = !stopped && lastPath != path ? handler : nil
        lastPath = path
        lock.unlock()
        callback?(path)
    }
}
