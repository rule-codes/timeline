#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Cardinal
    import Easing
    import Exponential
    import Rate
    import Rational
    import Spring
    import Standard_Library_Extensions
    import Testing
    import Timeline
    import Trigonometry

    extension Allocations {
        private static func made<Value, Failure: Swift.Error>(_ make: () throws(Failure) -> Value) -> Value {
            do throws(Failure) { return try make() } catch { preconditionFailure("the counted values are in order") }
        }

        static let timeline2: Swift.Int = 1
        static let timeline3: Rational = 1
        static let timeline4: Swift.Range<Rational> = Self.timeline3..<Self.timeline3
        static let timeline5: Timeline.Layer<Swift.Int> = Timeline.Layer<Int>(Self.timeline2, over: Self.timeline4)
        static let timeline6: [Rational] = [Self.timeline3]
        static let timeline7: Timeline.Series = made { try Timeline.Series(ordered: Self.timeline6) }
        static let timeline8: Timeline.Stack<Swift.Int>.Moment = Timeline.Stack<Int>.Moment(content: Self.timeline2, age: Self.timeline3, lifetime: Self.timeline4)
        static let timeline10: (content: Swift.Int, duration: Rational) = (content: Self.timeline2, duration: Self.timeline3)
        static let timeline11: [(content: Swift.Int, duration: Rational)] = [Self.timeline10]
        static let timeline12: [Swift.Int] = [1, 2, 3]
        static let timeline13: Swift.Double = 1.5
        static let timeline14: (Rational, Swift.Int) = (Self.timeline3, Self.timeline2)
        static let timeline15: [(Rational, Swift.Int)] = [Self.timeline14]
        static let timeline16: Timeline.Track<Swift.Int, Swift.Double> = made { try Timeline.Track<Int, Double>(ordered: Self.timeline15) }
        static let timeline17: Cardinal = 1
        static let timeline18: (at: Rational, peak: Swift.Double, lasting: Rational) = (at: Self.timeline3, peak: Self.timeline13, lasting: Self.timeline3)
        static let timeline19: [(at: Rational, peak: Swift.Double, lasting: Rational)] = [Self.timeline18]
        static let timeline20: (Rational, Swift.Double) = (Self.timeline3, Self.timeline13)
        static let timeline21: [(Rational, Swift.Double)] = [Self.timeline20]
        static let timeline22: Timeline.Track<Swift.Double, Swift.Double> = made { try Timeline.Track<Double, Double>(ordered: Self.timeline21) }
        static let timeline23: Spring<Swift.Double> = {
            do { return try Spring<Double>(frequency: 1.5, ratio: 1.5) } catch { preconditionFailure("the spring's values are positive") }
        }()

        @Test
        func `Timeline.Track.envelope builds its keyframes`() {
            let span: Swift.Range<Rational> = 0..<4
            // CEILING: The track keeps its keyframes and a closure for each of their segments' easing.
            Self.record("Timeline.Track.envelope(over:rise:fall:easing:)", expected: 9) {
                do { Benchmark.consume(try Timeline.Track<Swift.Double, Swift.Double>.envelope(over: span, rise: Self.timeline3, fall: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.Tail.spring keeps its easing`() {
            // CEILING: The tail keeps the easing and its own progress closure.
            Self.record("Timeline.Track.Tail.spring(toward:frequency:ratio:velocity:)", expected: 2) {
                do {
                    Benchmark.consume(
                        try Timeline.Track<Swift.Double, Swift.Double>.Tail.spring(toward: Self.timeline13, frequency: Self.timeline13, ratio: Self.timeline13, velocity: Self.timeline13)
                    )
                } catch {}
            }
        }

        @Test
        func `Timeline.Track.spring keeps its easing and its key`() {
            // CEILING: The track keeps the array of its one key beside the two closures of its tail.
            Self.record("Timeline.Track.spring(at:frequency:ratio:velocity:)", expected: 4) {
                do { Benchmark.consume(try Timeline.Track<Swift.Double, Swift.Double>.spring(at: Self.timeline3, frequency: Self.timeline13, ratio: Self.timeline13, velocity: Self.timeline13)) } catch
                {}
            }
        }

        @Test
        func `Timeline.Layer.age(at:) allocates 8`() {
            Self.record("Timeline.Layer.age(at:)", expected: 8) { Benchmark.consume(Self.timeline5.age(at: Self.timeline3)) }
        }

        @Test
        func `Timeline.Layer.alive(at:) allocates 4`() {
            Self.record("Timeline.Layer.alive(at:)", expected: 4) { Benchmark.consume(Self.timeline5.alive(at: Self.timeline3)) }
        }

        @Test
        func `Timeline.Layer.duration allocates 8`() {
            Self.record("Timeline.Layer.duration", expected: 8) { Benchmark.consume(Self.timeline5.duration) }
        }

        @Test
        func `Timeline.Layer.shifted(by:) allocates 22`() {
            Self.record("Timeline.Layer.shifted(by:)", expected: 22) { Benchmark.consume(Self.timeline5.shifted(by: Self.timeline3)) }
        }

        @Test
        func `Timeline.Loop.init(period:count:alternates:) allocates 2`() {
            Self.record("Timeline.Loop.init(period:count:alternates:)", expected: 2) {
                do { Benchmark.consume(try Timeline.Loop(period: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Series.count(at:) allocates 2`() {
            Self.record("Timeline.Series.count(at:)", expected: 2) { Benchmark.consume(Self.timeline7.count(at: Self.timeline3)) }
        }

        @Test
        func `Timeline.Stack.Moment.duration allocates 8`() {
            Self.record("Timeline.Stack.Moment.duration", expected: 8) { Benchmark.consume(Self.timeline8.duration) }
        }

        @Test
        func `Timeline.Stack.Moment.remaining allocates 17`() {
            Self.record("Timeline.Stack.Moment.remaining", expected: 17) { Benchmark.consume(Self.timeline8.remaining) }
        }

        @Test
        func `Timeline.Stack.sequence(_:from:overlap:) allocates 34`() {
            Self.record("Timeline.Stack.sequence(_:from:overlap:)", expected: 34) {
                do { Benchmark.consume(try Timeline.Stack<Int>.sequence(Self.timeline11)) } catch {}
            }
        }

        @Test
        func `Timeline.Stack.stagger(_:duration:from:every:) allocates 67`() {
            Self.record("Timeline.Stack.stagger(_:duration:from:every:)", expected: 67) {
                do { Benchmark.consume(try Timeline.Stack<Int>.stagger(Self.timeline12, duration: Self.timeline3, every: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.appending(_:after:) allocates 41`() {
            Self.record("Timeline.Track.appending(_:after:)", expected: 41) {
                do { Benchmark.consume(try Self.timeline16.appending(Self.timeline16, after: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.duration allocates 8`() {
            Self.record("Timeline.Track.duration", expected: 8) { Benchmark.consume(Self.timeline16.duration) }
        }

        @Test
        func `Timeline.Track.init(constant:at:) allocates 3`() {
            Self.record("Timeline.Track.init(constant:at:)", expected: 3) { Benchmark.consume(Timeline.Track<Int, Double>(constant: Self.timeline2)) }
        }

        @Test
        func `Timeline.Track.init(ordered:easing:) allocates 3`() {
            Self.record("Timeline.Track.init(ordered:easing:)", expected: 3) { do { Benchmark.consume(try Timeline.Track<Int, Double>(ordered: Self.timeline15)) } catch {} }
        }

        @Test
        func `A track copies its keyframes only for a caller that asks for all of them`() {
            let track = Self.timeline22
            let keyframes = track.keyframes
            let tail = Timeline.Track<Double, Double>.Tail(toward: 1) { $0 }
            Self.record("Timeline.Track.keyframes", expected: 2) { Benchmark.consume(track.keyframes) }
            Self.record("Timeline.Track.init(_:tail:)", expected: 1) { do { Benchmark.consume(try Timeline.Track<Double, Double>(keyframes)) } catch {} }
            Self.record("Timeline.Track.init(from:at:tail:)", expected: 1) { Benchmark.consume(Timeline.Track<Double, Double>(from: 0, tail: tail)) }
        }

        @Test
        func `Timeline.Track.map(_:) allocates 2`() {
            Self.record("Timeline.Track.map(_:)", expected: 2) { do { Benchmark.consume(try Self.timeline16.map({ _ in Self.timeline2 })) } catch {} }
        }

        @Test
        func `Timeline.Track.pulses(_:easing:) allocates 43`() {
            Self.record("Timeline.Track.pulses(_:easing:)", expected: 43) { do { Benchmark.consume(try Timeline.Track<Double, Double>.pulses(Self.timeline19)) } catch {} }
        }

        @Test
        func `Timeline.Track.ramp(at:lasting:easing:) allocates 19`() {
            Self.record("Timeline.Track.ramp(at:lasting:easing:)", expected: 19) {
                do { Benchmark.consume(try Timeline.Track<Double, Double>.ramp(at: Self.timeline3, lasting: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.reversed allocates 21`() {
            Self.record("Timeline.Track.reversed", expected: 21) { Benchmark.consume(Self.timeline16.reversed) }
        }

        @Test
        func `Timeline.Track.shifted(by:) allocates 13`() {
            Self.record("Timeline.Track.shifted(by:)", expected: 13) { Benchmark.consume(Self.timeline16.shifted(by: Self.timeline3)) }
        }

        @Test
        func `Timeline.Track.smooth(at:) allocates 2`() {
            Self.record("Timeline.Track.smooth(at:)", expected: 2) { Benchmark.consume(Self.timeline22.smooth(at: Self.timeline3)) }
        }

        @Test
        func `Timeline.Track.smooth(at:interpolating:) allocates 2`() {
            Self.record("Timeline.Track.smooth(at:interpolating:)", expected: 2) {
                do { Benchmark.consume(try Self.timeline16.smooth(at: Self.timeline3, interpolating: { _, _, _ in Self.timeline2 })) } catch {}
            }
        }

        @Test
        func `Timeline.Track.staggered(count:every:) allocates 23`() {
            Self.record("Timeline.Track.staggered(count:every:)", expected: 23) { Benchmark.consume(Self.timeline16.staggered(count: Self.timeline17, every: Self.timeline3)) }
        }

        @Test
        func `Timeline.Track.steps(_:) allocates 3`() {
            Self.record("Timeline.Track.steps(_:)", expected: 3) { do { Benchmark.consume(try Timeline.Track<Int, Double>.steps(Self.timeline15)) } catch {} }
        }

        @Test
        func `Timeline.Track.stretched(by:) allocates 23`() {
            Self.record("Timeline.Track.stretched(by:)", expected: 23) {
                do { Benchmark.consume(try Self.timeline16.stretched(by: Self.timeline3)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.value(at:) allocates 2`() {
            Self.record("Timeline.Track.value(at:)", expected: 2) { Benchmark.consume(Self.timeline22.value(at: Self.timeline3)) }
        }

        @Test
        func `Timeline.Track.value(at:interpolating:) allocates 2`() {
            Self.record("Timeline.Track.value(at:interpolating:)", expected: 2) {
                do { Benchmark.consume(try Self.timeline16.value(at: Self.timeline3, interpolating: { _, _, _ in Self.timeline2 })) } catch {}
            }
        }

        @Test
        func `A series keeps its instants in one array`() {
            Self.record("Timeline.Series.init(_:from:to:weights:)", expected: 1) {
                do { Benchmark.consume(try Timeline.Series(Self.timeline17, from: Self.timeline3, to: Self.timeline3, weights: Self.timeline6)) } catch {}
            }
        }

        @Test
        func `A weighted stagger keeps the array of its tracks and each track's keyframes`() {
            Self.record("Timeline.Track.staggered(count:over:weights:)", expected: 2) {
                do { Benchmark.consume(try Self.timeline16.staggered(count: Self.timeline17, over: Self.timeline3, weights: Self.timeline6)) } catch {}
            }
        }

        @Test
        func `Timeline.Track.Tail.spring keeps a given spring's easing`() {
            // CEILING: The tail keeps the easing and its own progress closure.
            Self.record("Timeline.Track.Tail.spring(toward:_:velocity:)", expected: 2) {
                Benchmark.consume(Timeline.Track<Swift.Double, Swift.Double>.Tail.spring(toward: Self.timeline13, Self.timeline23, velocity: Self.timeline13))
            }
        }

        @Test
        func `Timeline.Track.spring keeps a given spring's easing and its key`() {
            // CEILING: The track keeps the array of its one key beside the two closures of its tail.
            Self.record("Timeline.Track.spring(at:_:velocity:)", expected: 4) {
                Benchmark.consume(Timeline.Track<Swift.Double, Swift.Double>.spring(at: Self.timeline3, Self.timeline23, velocity: Self.timeline13))
            }
        }
    }
#endif
