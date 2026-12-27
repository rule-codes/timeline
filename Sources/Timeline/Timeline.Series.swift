import Standard_Library_Extensions

extension Timeline {
    public struct Series: Hashable, Sendable {
        public let instants: [Rational]

        public init(ordered instants: [Rational]) throws(Error) {
            guard zip(instants, instants.dropFirst()).allSatisfy({ $0 <= $1 }) else { throw .order }
            self.instants = instants
        }

        public init(_ count: Cardinal, from start: Rational, to end: Rational, weights: some Swift.Sequence<Rational>) throws(Error) {
            try self.init(ordered: Timeline.instants(count, from: start, to: end, weights: weights))
        }
    }
}

extension Timeline.Series {
    public func count(at time: Rational) -> Cardinal {
        Cardinal(UInt(clamping: instants.index(partitioning: { $0 > time })))
    }
}
