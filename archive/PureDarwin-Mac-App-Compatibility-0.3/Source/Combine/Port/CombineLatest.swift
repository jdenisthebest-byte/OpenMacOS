// SPDX-License-Identifier: MIT
// PureDarwin compatibility addition built on OpenCombine's real Publisher pipeline.

private enum PDLatestUpdate<A, B> { case a(A), b(B) }
private struct PDLatestState<A, B> {
    var a: A?
    var b: B?
    func applying(_ update: PDLatestUpdate<A,B>) -> Self {
        var copy = self
        switch update {
        case .a(let value): copy.a = .some(value)
        case .b(let value): copy.b = .some(value)
        }
        return copy
    }
    var pair: (A,B)? {
        guard let a, let b else { return nil }
        return (a,b)
    }
}

extension Publishers {
    public struct CombineLatest<A: Publisher, B: Publisher>: Publisher where A.Failure == B.Failure {
        public typealias Output = (A.Output, B.Output)
        public typealias Failure = A.Failure
        public let a: A
        public let b: B

        public init(_ a: A, _ b: B) { self.a = a; self.b = b }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            typealias Update = PDLatestUpdate<A.Output, B.Output>
            let first = a.map { Update.a($0) }.eraseToAnyPublisher()
            let second = b.map { Update.b($0) }.eraseToAnyPublisher()
            Publishers.MergeMany([first, second])
                .scan(PDLatestState<A.Output, B.Output>()) { $0.applying($1) }
                .compactMap { $0.pair }
                .receive(subscriber: subscriber)
        }
    }
}

extension Publisher {
    public func combineLatest<P: Publisher>(_ other: P) -> Publishers.CombineLatest<Self, P>
      where Failure == P.Failure {
        Publishers.CombineLatest(self, other)
    }
}
