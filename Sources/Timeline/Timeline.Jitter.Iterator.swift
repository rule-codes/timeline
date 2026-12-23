extension Timeline.Jitter {
    public struct Iterator: Swift.IteratorProtocol, Sendable {
        let jitter: Timeline.Jitter

        var index: UInt64
    }
}

extension Timeline.Jitter.Iterator {
    public mutating func next() -> Rational? {
        defer { index += 1 }
        return jitter.weight(at: index)
    }
}

extension Timeline.Jitter.Iterator: Swift.Equatable {}
extension Timeline.Jitter.Iterator: Swift.Hashable {}
