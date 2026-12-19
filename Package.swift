// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import CompilerPluginSupport
import Foundation
import PackageDescription

let package = Package(
  name: "SQLucid",
  // The oldest versions CI builds for. The current Xcode builds nothing older.
  platforms: [
    .macOS(.v12),
    .iOS(.v15),
    .tvOS(.v15),
    .watchOS(.v9),
    .visionOS(.v1),
  ],
  products: [
    .library(
      name: "SQLucid",
      targets: ["SQLucid"]
    )
  ],
  dependencies: [
    // The versions tested. Raise the upper bound once the next major passes the tests.
    .package(url: "https://github.com/swiftlang/swift-syntax.git", "602.0.0"..<"605.0.0")
  ],
  targets: [
    .macro(
      name: "SQLucidMacrosPlugin",
      dependencies: [
        .product(name: "SwiftDiagnostics", package: "swift-syntax"),
        .product(name: "SwiftParser", package: "swift-syntax"),
        .product(name: "SwiftSyntax", package: "swift-syntax"),
        .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
        .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
        .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
      ]
    ),
    .target(
      name: "SQLucid",
      dependencies: ["SQLucidMacrosPlugin"]
    ),
    .testTarget(
      name: "SQLucidTests",
      dependencies: ["SQLucid"]
    ),
    // A consumer with MainActor default isolation, the default for new Xcode apps.
    .testTarget(
      name: "SQLucidMainActorTests",
      dependencies: ["SQLucid"],
      swiftSettings: [.defaultIsolation(MainActor.self)]
    ),
    .testTarget(
      name: "SQLucidMacrosPluginTests",
      dependencies: [
        "SQLucidMacrosPlugin",
        .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
        .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
        .product(name: "SwiftSyntaxMacrosGenericTestSupport", package: "swift-syntax"),
      ]
    ),
  ]
)

// Xcode builds every test target in the package scheme even with -only-testing.
// The macro tests import a host-only executable and cannot be built for an iOS test run.
if ProcessInfo.processInfo.environment["SQLUCID_SKIP_MACRO_TESTS"] == "1" {
  package.targets.removeAll { $0.name == "SQLucidMacrosPluginTests" }
}
