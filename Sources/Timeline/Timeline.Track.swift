import Standard_Library_Extensions

extension Timeline {
    public struct Track<Value, Scalar: BinaryFloatingPoint & Sendable> {
        private let first: Keyframe

        private let rest: [Keyframe]

        public let tail: Tail?

        public init(_ keyframes: [Keyframe], tail: Tail? = nil) throws(Error) {
            guard let first = keyframes.first else { throw .empty }
            for index in 1..<keyframes.count {
                guard keyframes[index - 1].time < keyframes[index].time else { throw .order }
            }
            self.init(first: first, rest: Array(keyframes.dropFirst()), tail: tail)
        }

        private init(first: Keyframe, rest: [Keyframe], tail: Tail?) {
            self.first = first
            self.rest = rest
            self.tail = tail
        }
    }
}

extension Timeline.Track: Sendable where Value: Sendable {}

extension Timeline.Track {
    public init(ordered keys: [(Rational, Value)], easing: Easing<Scalar> = .linear) throws(Error) {
        try self.init(keys.map { Keyframe(at: $0.0, $0.1, easing: easing) })
    }

    public static func steps(_ keys: [(Rational, Value)]) throws(Error) -> Self {
        try Self(ordered: keys, easing: .hold)
    }

    public init(constant value: Value, at time: Rational = .zero) {
        self.init(first: Keyframe(at: time, value), rest: [], tail: nil)
    }

    public init(from value: Value, at time: Rational = .zero, tail: Tail) {
        self.init(first: Keyframe(at: time, value), rest: [], tail: tail)
    }

    public var keyframes: [Keyframe] { [first] + rest }

    private var last: Keyframe { rest.last ?? first }

    public var start: Rational { first.time }

    public var end: Rational { last.time }

    public var duration: Rational { end - start }

    public func value<Failure: Swift::Error>(
        at time: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let (passed, ahead) = parted(at: time)
        let from = passed.last ?? first
        guard time > from.time else { return from.value }
        guard let to = ahead.first else { return try ending(at: time, interpolating: interpolate) }
        var elapsed = (time - from.time).approximation(as: Scalar.self)
        var duration = (to.time - from.time).approximation(as: Scalar.self)
        if !duration.isFinite {
            (elapsed, duration) = (Self.ratio(time - from.time, to.time - from.time), 1)
        }
        let share = from.easing.progress(elapsed, duration)
        if share == 0 { return from.value }
        if share == 1 { return to.value }
        return try interpolate(from.value, to.value, share)
    }

    public func value<Failure: Swift::Error>(
        at time: Rational,
        looping loop: Timeline.Loop,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        try value(at: start + loop.time(at: time - start), interpolating: interpolate)
    }

    public func smooth<Failure: Swift::Error>(
        at time: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let (passed, ahead) = parted(at: time)
        let from = passed.last ?? first
        guard time > from.time else { return from.value }
        guard let to = ahead.first else { return try ending(at: time, interpolating: interpolate) }
        let span = to.time - from.time
        let before = passed.isEmpty ? nil : passed.dropLast().last ?? first
        let after = ahead.dropFirst().first
        let leaving = try Self.control(from.value, behind: before, ahead: to, over: span, interpolating: interpolate)
        let entering = try Self.control(to.value, behind: after, ahead: from, over: span, interpolating: interpolate)
        let t = Self.ratio(time - from.time, span)
        let first = try interpolate(from.value, leaving, t)
        let middle = try interpolate(leaving, entering, t)
        let last = try interpolate(entering, to.value, t)
        return try interpolate(try interpolate(first, middle, t), try interpolate(middle, last, t), t)
    }

    private func parted(at time: Rational) -> (passed: ArraySlice<Keyframe>, ahead: ArraySlice<Keyframe>) {
        let next = rest.index(partitioning: { $0.time > time })
        return (rest[..<next], rest[next...])
    }

    private func ending<Failure: Swift::Error>(
        at time: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        guard let tail else { return last.value }
        return try interpolate(last.value, tail.value, tail.progress((time - last.time).approximation(as: Scalar.self)))
    }

    private static func control<Failure: Swift::Error>(
        _ value: Value,
        behind: Keyframe?,
        ahead: Keyframe,
        over span: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        guard let behind else { return try interpolate(value, ahead.value, 1 / 3) }
        let reach = 3 * (ahead.time - behind.time).absolute
        let lever = ratio(reach, reach - span)
        return try interpolate(try interpolate(behind.value, value, lever), ahead.value, ratio(span, reach))
    }

    private static func ratio(_ time: Rational, _ other: Rational) -> Scalar {
        Rational.approximation(of: time.numerator * other.denominator, over: time.denominator * other.numerator, as: Scalar.self)
    }
}

extension Timeline.Track {
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Value) throws(Failure) -> Result
    ) throws(Failure) -> Timeline.Track<Result, Scalar> {
        typealias Mapped = Timeline.Track<Result, Scalar>
        func mapped(_ keyframe: Keyframe) throws(Failure) -> Mapped.Keyframe {
            Mapped.Keyframe(at: keyframe.time, try transform(keyframe.value), easing: keyframe.easing)
        }
        let (first, rest) = (try mapped(first), try rest.map(mapped))
        guard let tail else { return Mapped(first: first, rest: rest, tail: nil) }
        return Mapped(first: first, rest: rest, tail: Mapped.Tail(toward: try transform(tail.value), tail.progress))
    }

    private func moved(_ time: (Rational) -> Rational) -> Self {
        func moved(_ keyframe: Keyframe) -> Keyframe { Keyframe(at: time(keyframe.time), keyframe.value, easing: keyframe.easing) }
        return Self(first: moved(first), rest: rest.map(moved), tail: tail)
    }

    public func shifted(by offset: Rational) -> Self { moved { $0 + offset } }

    public func stretched(by factor: Rational) throws(Error) -> Self {
        guard factor > .zero else { throw .factor }
        return moved { start + ($0 - start) * factor }
    }

    public var reversed: Self {
        let (start, end) = (start, end)
        var leading = Keyframe(at: end, first.value)
        var result: [Keyframe] = []
        result.reserveCapacity(rest.count)
        var leaving = first.easing.reversed
        for keyframe in rest {
            result.append(leading)
            leading = Keyframe(at: start + (end - keyframe.time), keyframe.value, easing: leaving)
            leaving = keyframe.easing.reversed
        }
        result.reverse()
        return Self(first: leading, rest: result, tail: nil)
    }

    public func appending(_ other: Self, after gap: Rational) throws(Error) -> Self {
        guard gap > .zero else { throw .order }
        return Self(first: first, rest: rest + other.shifted(by: end + gap - other.start).keyframes, tail: other.tail)
    }

    public func staggered(count: Cardinal, every interval: Rational) -> [Self] {
        var result: [Self] = []
        var offset = Rational.zero
        for _ in 0..<UInt(count) {
            result.append(shifted(by: offset))
            offset += interval
        }
        return result
    }

    public func staggered(count: Cardinal, over span: Rational, weights: some Swift.Sequence<Rational>) throws(Timeline.Series.Error) -> [Self] {
        try Timeline.instants(count, from: .zero, to: span, weights: weights) { shifted(by: $0) }
    }
}

extension Timeline.Track where Value == Scalar {
    public static func ramp(at start: Rational, lasting duration: Rational, easing: Easing<Scalar> = .linear) throws(Error) -> Self {
        try Self([Keyframe(at: start, 0, easing: easing), Keyframe(at: start + duration, 1)])
    }

    public static func envelope(
        over interval: Range<Rational>,
        rise: Rational,
        fall: Rational,
        easing: Easing<Scalar> = .linear
    ) throws(Error) -> Self {
        let (risen, falling) = (interval.lowerBound + rise, interval.upperBound - fall)
        guard risen <= falling else { throw .order }
        var keyframes: [Keyframe] = []
        keyframes.reserveCapacity(4)
        keyframes.append(Keyframe(at: interval.lowerBound, 0, easing: easing))
        keyframes.append(Keyframe(at: risen, 1, easing: easing))
        if falling > risen { keyframes.append(Keyframe(at: falling, 1, easing: easing)) }
        keyframes.append(Keyframe(at: interval.upperBound, 0))
        return try Self(keyframes)
    }

    public static func pulses(
        _ pulses: [(at: Rational, peak: Scalar, lasting: Rational)],
        easing: Easing<Scalar> = .linear
    ) throws(Error) -> Self {
        guard let first = pulses.first else { return Self(constant: 0) }
        var keyframes = [Keyframe(at: first.at - first.lasting, 0, easing: .hold)]
        keyframes.reserveCapacity(2 * pulses.count + 1)
        for pulse in pulses {
            keyframes.append(Keyframe(at: pulse.at, pulse.peak, easing: easing))
            keyframes.append(Keyframe(at: pulse.at + pulse.lasting, 0, easing: .hold))
        }
        return try Self(keyframes)
    }

    public func value(at time: Rational) -> Value {
        value(at: time, interpolating: { $0.interpolated(to: $1, at: $2) })
    }

    public func value(at time: Rational, looping loop: Timeline.Loop) -> Value {
        value(at: time, looping: loop, interpolating: { $0.interpolated(to: $1, at: $2) })
    }

    public func smooth(at time: Rational) -> Value {
        smooth(at: time, interpolating: { $0.interpolated(to: $1, at: $2) })
    }
}

extension Timeline.Track where Value == Scalar, Scalar: Exponential.`Protocol` & Trigonometry.Circular {
    public static func spring(at start: Rational, _ spring: Spring<Scalar>, velocity: Scalar = 0) -> Self {
        Self(from: 0, at: start, tail: .spring(toward: 1, spring, velocity: velocity))
    }

    public static func spring(at start: Rational, frequency: Scalar, ratio: Scalar, velocity: Scalar = 0) throws(Spring<Scalar>.Error) -> Self {
        try Self(from: 0, at: start, tail: .spring(toward: 1, frequency: frequency, ratio: ratio, velocity: velocity))
    }
}
