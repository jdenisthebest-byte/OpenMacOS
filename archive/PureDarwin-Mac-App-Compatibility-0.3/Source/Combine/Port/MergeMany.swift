extension Publishers {
    /// Interleaves values from publishers of a single concrete type.
    public struct MergeMany<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let publishers: [Upstream]

        public init(_ upstream: Upstream...) {
            publishers = upstream
        }

        public init<S>(_ upstream: S) where S: Swift.Sequence, S.Element == Upstream {
            publishers = Array(upstream)
        }

        public func receive<S: Subscriber>(subscriber: S)
            where S.Input == Output, S.Failure == Failure {
            let sources = Publishers.Sequence<[Upstream], Failure>(sequence: publishers)
            // Sequence supplies the children; FlatMap owns child subscription
            // lifetime, output demand/buffering, cancellation and completion.
            Publishers.FlatMap(upstream: sources, maxPublishers: .unlimited) { $0 }
                .receive(subscriber: subscriber)
        }

        public func merge(with other: Upstream) -> Publishers.MergeMany<Upstream> {
            Publishers.MergeMany(publishers + [other])
        }
    }
}
