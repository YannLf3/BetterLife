// swift-tools-version: 6.2
import PackageDescription

// Package partagé entre l'app iPhone, l'app montre et les widgets.
let package = Package(
    name: "BetterLifeKit",
    defaultLocalization: "fr",
    platforms: [
        .iOS("27.0"),
        .watchOS("27.0"),
        .macOS("27.0") // uniquement pour lancer les tests en ligne de commande sur le Mac
    ],
    products: [
        .library(name: "BetterLifeKit", targets: ["BetterLifeKit"])
    ],
    targets: [
        .target(name: "BetterLifeKit"),
        .testTarget(name: "BetterLifeKitTests", dependencies: ["BetterLifeKit"])
    ]
)
