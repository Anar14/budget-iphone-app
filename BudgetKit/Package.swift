// swift-tools-version:5.9
import PackageDescription

// BudgetKit holds the app's pure logic (money, dates, CSV, Spendee import,
// Excel export, categorisation, reports). It has no UI and no database code,
// so it can be tested on any machine with `swift test`, including Linux.
let package = Package(
    name: "BudgetKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BudgetKit", targets: ["BudgetKit"])
    ],
    targets: [
        .target(name: "BudgetKit"),
        .testTarget(name: "BudgetKitTests", dependencies: ["BudgetKit"])
    ]
)
