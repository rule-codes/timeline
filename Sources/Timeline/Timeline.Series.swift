extension Timeline {
    public struct Series: Hashable, Sendable {
        public let instants: [Rational]

        public init(ordered instants: [Rational]) {
            precondition(zip(instants, instants.dropFirst()).allSatisfy { $0 <= $1 }, "A series' instants never go back")
            self.instants = instants
        }

        public init(_ count: Cardinal, from start: Rational, to end: Rational, weights: some Swift.Sequence<Rational>) {
            self.init(ordered: Timeline.instants(count, from: start, to: end, weights: weights))
        }
    }
}

extension Timeline.Series {
    public func count(at time: Rational) -> Cardinal {
        var low = instants.startIndex
        var high = instants.endIndex
        while low < high {
            let middle = low + (high - low) / 2
            if instants[middle] <= time { low = middle + 1 } else { high = middle }
        }
        return Cardinal(UInt(low))
    }
}
