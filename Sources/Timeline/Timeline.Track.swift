import Standard_Library_Extensions

extension Timeline {
    public struct Track<Value, Scalar: BinaryFloatingPoint & Sendable> {
        public let keyframes: [Keyframe]

        public let tail: Tail?

        public init(_ keyframes: [Keyframe], tail: Tail? = nil) throws(Error) {
            guard !keyframes.isEmpty else { throw .empty }
            for index in 1..<keyframes.count {
                guard keyframes[index - 1].time < keyframes[index].time else { throw .order }
            }
            self.keyframes = keyframes
            self.tail = tail
        }
    }
}

extension Timeline.Track: Sendable where Value: Sendable {}

extension Timeline.Track {
    private init(arranged keyframes: [Keyframe], tail: Tail?) {
        self.keyframes = keyframes
        self.tail = tail
    }

    public init(ordered keys: [(Rational, Value)], easing: Easing<Scalar> = .linear) throws(Error) {
        try self.init(keys.map { Keyframe(at: $0.0, $0.1, easing: easing) })
    }

    public static func steps(_ keys: [(Rational, Value)]) throws(Error) -> Self {
        try Self(ordered: keys, easing: .hold)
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
        let (low, high) = segment(at: time)
        let from = keyframes[low]
        guard time > from.time else { return from.value }
        guard high < keyframes.endIndex else { return try ending(at: time, interpolating: interpolate) }
        return try curve(at: time, from: low, to: high, interpolating: interpolate)
    }

    private func curve<Failure: Swift::Error>(
        at time: Rational,
        from low: Int,
        to high: Int,
        interpolating interpolate: (Value, Value, Scalar) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        let from = keyframes[low]
        let to = keyframes[high]
        let span = to.time - from.time
        let before = low > 0 ? keyframes[low - 1] : nil
        let after = high < keyframes.endIndex - 1 ? keyframes[high + 1] : nil
        let leaving = try Self.control(from.value, behind: before, ahead: to, over: span, interpolating: interpolate)
        let entering = try Self.control(to.value, behind: after, ahead: from, over: span, interpolating: interpolate)
        let t = Self.ratio(time - from.time, span)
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
        var result: [Timeline.Track<Result, Scalar>.Keyframe] = []
        result.reserveCapacity(keyframes.count)
        for keyframe in keyframes {
            result.append(.init(at: keyframe.time, try transform(keyframe.value), easing: keyframe.easing))
        }
        guard let tail else { return Timeline.Track<Result, Scalar>(arranged: result, tail: nil) }
        return Timeline.Track<Result, Scalar>(arranged: result, tail: .init(toward: try transform(tail.value), tail.progress))
    }

    public func shifted(by offset: Rational) -> Self {
        var result: [Keyframe] = []
        result.reserveCapacity(keyframes.count)
        for index in keyframes.indices {
            let keyframe = keyframes[index]
            result.append(Keyframe(at: keyframe.time + offset, keyframe.value, easing: keyframe.easing))
        }
        return Self(arranged: result, tail: tail)
    }

    public func stretched(by factor: Rational) throws(Error) -> Self {
        guard factor > .zero else { throw .factor }
        let start = start
        return Self(arranged: keyframes.map { Keyframe(at: start + ($0.time - start) * factor, $0.value, easing: $0.easing) }, tail: tail)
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
        return Self(arranged: result, tail: nil)
    }

    public func appending(_ other: Self, after gap: Rational) throws(Error) -> Self {
        guard gap > .zero else { throw .order }
        return Self(arranged: keyframes + other.shifted(by: end + gap - other.start).keyframes, tail: other.tail)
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
