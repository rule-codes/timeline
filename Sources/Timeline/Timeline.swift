public enum Timeline {}

extension Timeline {
    public static func instants(
        _ count: Cardinal,
        from start: Rational,
        to end: Rational,
        weights: some Swift.Sequence<Rational>
    ) throws(Series.Error) -> [Rational] {
        try instants(count, from: start, to: end, weights: weights) { $0 }
    }

    static func instants<Element>(
        _ count: Cardinal,
        from start: Rational,
        to end: Rational,
        weights: some Swift.Sequence<Rational>,
        _ element: (Rational) -> Element
    ) throws(Series.Error) -> [Element] {
        let count = Int(clamping: count)
        guard count > 1 else { return count == 1 ? [element(start)] : [] }
        let gaps = Array(weights.prefix(count - 1))
        guard gaps.count == count - 1, gaps.allSatisfy({ $0 >= .zero }) else { throw .weights }
        let total = gaps.reduce(Rational.zero, +)
        let unit: Rational
        do throws(Rational.Error) {
            unit = try (end - start).divided(by: total)
        } catch {
            throw .weights
        }
        var result = [element(start)]
        result.reserveCapacity(count)
        var reached = Rational.zero
        for gap in gaps {
            reached += gap
            result.append(element(start + reached * unit))
        }
        return result
    }
}
