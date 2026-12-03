// swift-tools-version: 6.0
import PackageDescription

// Mullion is everything that isn't drawing, so `swift test` covers it headless. MullionUI draws it with SwiftUI.
let package = Package(
    name: "Mullion",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Mullion", targets: ["Mullion"]),
        .library(name: "MullionUI", targets: ["MullionUI"]),
        .executable(name: "shop", targets: ["ShopApp"]),
    ],
    targets: [
        .target(name: "Mullion", resources: [.copy("Resources/prelude.js"), .copy("Resources/mullion.d.ts")]),
        .target(name: "MullionUI", dependencies: ["Mullion"]),
        .target(name: "ShopCore", dependencies: ["Mullion"], path: "Examples/Shop/Core", resources: [.copy("shop.js"), .copy("sheet.js")]),
        .executableTarget(name: "ShopApp", dependencies: ["ShopCore", "MullionUI"], path: "Examples/Shop/App"),
        .testTarget(name: "MullionTests", dependencies: ["Mullion", "ShopCore"]),
    ]
)
