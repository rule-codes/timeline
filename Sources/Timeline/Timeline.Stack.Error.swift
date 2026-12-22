extension Timeline.Stack {
    public enum Error: Swift::Error, Equatable {
        case overlap
        case duration
        case cuts
    }
}
