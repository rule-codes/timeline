public enum Timeline {}

extension Timeline {
    public static func instants(
        _ count: Cardinal,
        from start: Rational,
        to end: Rational,
        weights: some Swift.Sequence<Rational>
    ) -> [Rational] {
        let count = Int(bitPattern: count)
        guard count > 1 else { return count == 1 ? [start] : [] }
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
        var result = [start]
        result.reserveCapacity(count)
        var reached = Rational.zero
        for gap in gaps {
            reached += gap
            result.append(start + reached * unit)
        }
        return result
    }
}
