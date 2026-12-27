import Standard_Library_Extensions

extension Timeline {
    public struct Track<Value, Scalar: BinaryFloatingPoint & Sendable> {
        public let keyframes: [Keyframe]

        public let tail: Tail?

        public init(_ keyframes: [Keyframe], tail: Tail? = nil) throws(Error) {
            guard !keyframes.isEmpty else { throw .empty }
            guard keyframes.indices.dropFirst().allSatisfy({ keyframes[$0 - 1].time < keyframes[$0].time }) else { throw .order }
            self.keyframes = keyframes
            self.tail = tail
        }
    }
}

extension Timeline.Track: Sendable where Value: Sendable {}

extension Timeline.Track {
    public init(ordered keyframes: [Keyframe], tail: Tail? = nil) {
        precondition(!keyframes.isEmpty, "A track has at least one keyframe")
        precondition(keyframes.indices.dropFirst().allSatisfy { keyframes[$0 - 1].time < keyframes[$0].time }, "A track's instants strictly increase")
        self.keyframes = keyframes
        self.tail = tail
    }

    public init(ordered keys: [(Rational, Value)], easing: Easing<Scalar> = .linear) {
        self.init(ordered: keys.map { Keyframe(at: $0.0, $0.1, easing: easing) })
    }

    public static func steps(_ keys: [(Rational, Value)]) -> Self {
        Self(ordered: keys, easing: .hold)
    }

    public init(constant value: Value, at time: Rational = .zero) {
        self.keyframes = [Keyframe(at: time, value)]
        self.tail = nil
    }

    public init(from value: Value, at time: Rational = .zero, tail: Tail) {
        self.keyframes = [Keyframe(at: time, value)]
        self.tail = tail
    }

    public var start: Rational { keyframes[keyframes.startIndex].time }

    public var end: Rational { keyframes[keyframes.endIndex - 1].time }

    public var duration: Rational { end - start }

    public func value<Failure: Swift::Error>(
        at time: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let (low, high) = segment(at: time)
        let from = keyframes[low]
        guard time > from.time else { return from.value }
        guard high < keyframes.endIndex else { return try ending(at: time, interpolating: interpolate) }
        let to = keyframes[high]
        var elapsed = (time - from.time).approximation(as: Scalar.self)
        var duration = (to.time - from.time).approximation(as: Scalar.self)
        if !duration.isFinite {
            (elapsed, duration) = (Self.ratio(time - from.time, to.time - from.time).approximation(as: Scalar.self), 1)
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
        let (low, high) = segment(at: time)
        let from = keyframes[low]
        guard time > from.time else { return from.value }
        guard high < keyframes.endIndex else { return try ending(at: time, interpolating: interpolate) }
        let to = keyframes[high]
        let leaving = try control(at: low, toward: high, interpolating: interpolate)
        let entering = try control(at: high, toward: low, interpolating: interpolate)
        let t = Self.ratio(time - from.time, to.time - from.time).approximation(as: Scalar.self)
        let first = try interpolate(from.value, leaving, t)
        let middle = try interpolate(leaving, entering, t)
        let last = try interpolate(entering, to.value, t)
        return try interpolate(try interpolate(first, middle, t), try interpolate(middle, last, t), t)
    }

    private func segment(at time: Rational) -> (Int, Int) {
        var low = keyframes.startIndex
        var high = keyframes.endIndex
        while high - low > 1 {
            let middle = low + (high - low) / 2
            if keyframes[middle].time <= time { low = middle } else { high = middle }
        }
        return (low, high)
    }

    private func ending<Failure: Swift::Error>(
        at time: Rational,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let last = keyframes[keyframes.endIndex - 1]
        guard let tail else { return last.value }
        return try interpolate(last.value, tail.value, tail.progress((time - last.time).approximation(as: Scalar.self)))
    }

    private func control<Failure: Swift::Error>(
        at index: Int,
        toward other: Int,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let lower = Swift.max(index - 1, keyframes.startIndex)
        let upper = Swift.min(index + 1, keyframes.endIndex - 1)
        let (behind, ahead) = other > index ? (lower, upper) : (upper, lower)
        let span = other > index ? keyframes[other].time - keyframes[index].time : keyframes[index].time - keyframes[other].time
        let reach = 3 * (keyframes[upper].time - keyframes[lower].time)
        let share = Self.ratio(span, reach).approximation(as: Scalar.self)
        let value = keyframes[index].value
        guard behind != index else { return try interpolate(value, keyframes[ahead].value, share) }
        let lever = Self.ratio(reach, reach - span).approximation(as: Scalar.self)
        return try interpolate(try interpolate(keyframes[behind].value, value, lever), keyframes[ahead].value, share)
    }

    private static func ratio(_ time: Rational, _ other: Rational) -> Rational {
        do throws(Rational.Error) {
            return try time.divided(by: other)
        } catch {
            preconditionFailure("A segment of a track is not empty")
        }
    }
}

extension Timeline.Track {
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Value) throws(Failure) -> Result
    ) throws(Failure) -> Timeline.Track<Result, Scalar> {
        var result: [Timeline.Track<Result, Scalar>.Keyframe] = []
        result.reserveCapacity(keyframes.count)
        for keyframe in keyframes {
            result.append(.init(at: keyframe.time, try transform(keyframe.value), easing: keyframe.easing))
        }
        guard let tail else { return Timeline.Track<Result, Scalar>(ordered: result) }
        return Timeline.Track<Result, Scalar>(ordered: result, tail: .init(toward: try transform(tail.value), tail.progress))
    }

    public func shifted(by offset: Rational) -> Self {
        var result: [Keyframe] = []
        result.reserveCapacity(keyframes.count)
        for index in keyframes.indices {
            let keyframe = keyframes[index]
            result.append(Keyframe(at: keyframe.time + offset, keyframe.value, easing: keyframe.easing))
        }
        return Self(ordered: result, tail: tail)
    }

    public func stretched(by factor: Rational) throws(Error) -> Self {
        guard factor > .zero else { throw .factor }
        let start = start
        return Self(ordered: keyframes.map { Keyframe(at: start + ($0.time - start) * factor, $0.value, easing: $0.easing) }, tail: tail)
    }

    public var reversed: Self {
        let (start, end) = (start, end)
        var result: [Keyframe] = []
        result.reserveCapacity(keyframes.count)
        var leaving: Easing<Scalar> = .linear
        for keyframe in keyframes {
            result.append(Keyframe(at: start + (end - keyframe.time), keyframe.value, easing: leaving))
            leaving = keyframe.easing.reversed
        }
        result.reverse()
        return Self(ordered: result)
    }

    public func appending(_ other: Self, after gap: Rational) throws(Error) -> Self {
        guard gap > .zero else { throw .order }
        return Self(ordered: keyframes + other.shifted(by: end + gap - other.start).keyframes, tail: other.tail)
    }

    public func staggered(count: Cardinal, every interval: Rational) -> [Self] {
        var result: [Self] = []
        var offset = Rational.zero
        for _ in (0..<Int(bitPattern: count)) {
            result.append(shifted(by: offset))
            offset += interval
        }
        return result
    }

    public func staggered(count: Cardinal, over span: Rational, weights: some Swift.Sequence<Rational>) -> [Self] {
        Timeline.instants(count, from: .zero, to: span, weights: weights) { shifted(by: $0) }
    }
}

extension Timeline.Track where Value == Scalar {
    public static func ramp(at start: Rational, lasting duration: Rational, easing: Easing<Scalar> = .linear) -> Self {
        precondition(duration > .zero, "A ramp lasts a positive duration")
        return Self(ordered: [Keyframe(at: start, 0, easing: easing), Keyframe(at: start + duration, 1)])
    }

    public static func envelope(
        over interval: Range<Rational>,
        rise: Rational,
        fall: Rational,
        easing: Easing<Scalar> = .linear
    ) -> Self {
        precondition(rise > .zero && fall > .zero, "An envelope rises and falls over positive durations")
        let (risen, falling) = (interval.lowerBound + rise, interval.upperBound - fall)
        precondition(risen <= falling, "An envelope has risen before it falls")
        var keyframes: [Keyframe] = []
        keyframes.reserveCapacity(4)
        keyframes.append(Keyframe(at: interval.lowerBound, 0, easing: easing))
        keyframes.append(Keyframe(at: risen, 1, easing: easing))
        if falling > risen { keyframes.append(Keyframe(at: falling, 1, easing: easing)) }
        keyframes.append(Keyframe(at: interval.upperBound, 0))
        return Self(ordered: keyframes)
    }

    public static func pulses(
        _ pulses: [(at: Rational, peak: Scalar, lasting: Rational)],
        easing: Easing<Scalar> = .linear
    ) -> Self {
        guard let first = pulses.first else { return Self(constant: 0) }
        var keyframes = [Keyframe(at: first.at - first.lasting, 0, easing: .hold)]
        keyframes.reserveCapacity(2 * pulses.count + 1)
        var previous: Rational?
        for pulse in pulses {
            precondition(pulse.lasting > .zero, "A pulse lasts a positive duration")
            if let previous { precondition(pulse.at > previous, "A pulse starts after the one before has died away") }
            keyframes.append(Keyframe(at: pulse.at, pulse.peak, easing: easing))
            keyframes.append(Keyframe(at: pulse.at + pulse.lasting, 0, easing: .hold))
            previous = pulse.at + pulse.lasting
        }
        return Self(ordered: keyframes)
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
