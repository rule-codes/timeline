public enum Timeline {}

extension Timeline {
    public static func instants(
        _ count: Cardinal,
        from start: Rational,
        to end: Rational,
        weights: some Swift.Sequence<Rational>
    ) -> [Rational] {
        instants(count, from: start, to: end, weights: weights) { $0 }
    }

    static func instants<Element>(
        _ count: Cardinal,
        from start: Rational,
        to end: Rational,
        weights: some Swift.Sequence<Rational>,
        _ element: (Rational) -> Element
    ) -> [Element] {
        let count = Int(clamping: count)
        guard count > 1 else { return count == 1 ? [element(start)] : [] }
        let gaps = Array(weights.prefix(count - 1))
        precondition(gaps.count == count - 1, "A stagger draws one weight for each gap")
        precondition(gaps.allSatisfy { $0 >= .zero }, "A gap's weight is not negative")
        let total = gaps.reduce(Rational.zero, +)
        precondition(total > .zero, "A stagger's weights are not all zero")
        let unit: Rational
        do throws(Rational.Error) {
            unit = try (end - start).divided(by: total)
        } catch {
            preconditionFailure("The weights' total is positive")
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
