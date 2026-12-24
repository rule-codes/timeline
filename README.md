# timeline

Use this package when values change over time and you must be able to ask for any instant on its own: an animation rendered frame by frame, out of order or in parallel.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/timeline", branch: "main")`
- `.product(name: "Timeline", package: "timeline")`

## Products

- `Timeline` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Timeline

- `Timeline` (enum)
- `Timeline.Jitter` (struct)
- `Timeline.Jitter.Iterator` (struct)
- `Timeline.Layer` (struct)
- `Timeline.Loop` (struct)
- `Timeline.Loop.Error` (enum)
- `Timeline.Series` (struct)
- `Timeline.Stack` (struct)
- `Timeline.Stack.Error` (enum)
- `Timeline.Stack.Moment` (struct)
- `Timeline.Track` (struct)
- `Timeline.Track.Error` (enum)
- `Timeline.Track.Keyframe` (struct)
- `Timeline.Track.Tail` (struct)
