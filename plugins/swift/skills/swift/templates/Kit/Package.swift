// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ShopKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "ShopContract", targets: ["ShopContract"]),
        .library(name: "ShopContent", targets: ["ShopContent"]),
        .library(name: "ShopModel", targets: ["ShopModel"]),
        .library(name: "ShopUI", targets: ["ShopUI"]),
    ],
    targets: [
        .target(name: "ShopContract"),
        .target(name: "ShopContent", dependencies: ["ShopContract"]),
        .target(name: "ShopModel", dependencies: ["ShopContract", "ShopContent"]),
        // Never ShopModel: a view cannot load.
        .target(name: "ShopUI", dependencies: ["ShopContent"]),
        .testTarget(name: "ShopContentTests", dependencies: ["ShopContract", "ShopContent"]),
        .testTarget(
            name: "ShopModelTests",
            dependencies: ["ShopContract", "ShopContent", "ShopModel", "ShopTestSupport"]
        ),
        // Views in a window of the Mac; without AppKit it holds no test.
        .testTarget(name: "ShopUITests", dependencies: ["ShopContent", "ShopUI", "ShopTestSupport"]),
        // Waiting with a limit, for both kinds of tests.
        .target(name: "ShopTestSupport", path: "Tests/ShopTestSupport"),
    ]
)

// Xcode's setting for warnings does not reach a package, so it stands here once more.
for target in package.targets {
    target.swiftSettings = [.treatAllWarnings(as: .error)]
}
