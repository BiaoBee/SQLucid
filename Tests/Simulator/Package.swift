// swift-tools-version: 6.2

import Foundation
import PackageDescription

guard let source = ProcessInfo.processInfo.environment["SQLUCID_SOURCE"] else {
  fatalError("SQLUCID_SOURCE must point to the SQLucid package")
}

let package = Package(
  name: "SQLucidSimulator",
  platforms: [.iOS(.v15)],
  products: [.library(name: "SQLucidSimulator", targets: ["SimulatorSupport"])],
  dependencies: [.package(name: "SQLucid", path: source)],
  targets: [
    .target(name: "SimulatorSupport"),
    .testTarget(
      name: "SQLucidTests",
      dependencies: [.product(name: "SQLucid", package: "SQLucid")]
    ),
    .testTarget(
      name: "SQLucidMainActorTests",
      dependencies: [.product(name: "SQLucid", package: "SQLucid")],
      swiftSettings: [.defaultIsolation(MainActor.self)]
    ),
  ]
)
