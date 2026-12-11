// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "timeline",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [.library(name: "Timeline", targets: ["Timeline"])],
    dependencies: [
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/easing", branch: "main"),
        .package(url: "https://github.com/rule-codes/exponential", branch: "main"),
        .package(url: "https://github.com/rule-codes/rate", branch: "main"),
        .package(url: "https://github.com/rule-codes/rational", branch: "main"),
        .package(url: "https://github.com/rule-codes/spring", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-codes/threefry", branch: "main"),
        .package(url: "https://github.com/rule-codes/trigonometry", branch: "main"),
    ],
    targets: [
        .target(
            name: "Timeline",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Easing", package: "easing"),
                .product(name: "Exponential", package: "exponential"),
                .product(name: "Rate", package: "rate"),
                .product(name: "Rational", package: "rational"),
                .product(name: "Spring", package: "spring"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .product(name: "Threefry", package: "threefry"),
                .product(name: "Trigonometry", package: "trigonometry"),
            ]
        ),
        .testTarget(
            name: "Timeline Tests",
            dependencies: [
                .product(name: "Lock", package: "lock"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .target(name: "Timeline"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
