// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "tiptap",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "TipTapCore"),
    .executableTarget(name: "tiptap", dependencies: ["TipTapCore"]),
    .testTarget(name: "TipTapCoreTests", dependencies: ["TipTapCore"]),
  ]
)
