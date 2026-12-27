extension Timeline.Track {
    public struct Tail {
        public var value: Value

        public let progress: @Sendable (_ elapsed: Scalar) -> Scalar

        public init(toward value: Value, _ progress: @escaping @Sendable (_ elapsed: Scalar) -> Scalar) {
            self.value = value
            self.progress = progress
        }
    }
}

extension Timeline.Track.Tail: Sendable where Value: Sendable {}

extension Timeline.Track.Tail where Scalar: Exponential.`Protocol` & Trigonometry.Circular {
    public static func spring(toward value: Value, _ spring: Spring<Scalar>, velocity: Scalar = 0) -> Self {
        let easing = Easing<Scalar>.spring(spring, velocity: velocity)
        return Self(toward: value) { elapsed in easing.progress(elapsed, elapsed) }
    }

    public static func spring(toward value: Value, frequency: Scalar, ratio: Scalar, velocity: Scalar = 0) throws(Spring<Scalar>.Error) -> Self {
        let easing = try Easing<Scalar>.spring(frequency: frequency, ratio: ratio, velocity: velocity)
        return Self(toward: value) { elapsed in easing.progress(elapsed, elapsed) }
    }
}
