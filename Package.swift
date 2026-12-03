// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "PoDoFo",
    platforms: [ .iOS("16.3") ],
    products: [ .library(name: "PoDoFo", targets: ["PoDoFo"]) ],
    targets: [
        .binaryTarget(
            name: "PoDoFo",
            url: "https://github.com/Doko-Demo-Doa/podofo/releases/download/v0.1.3/PoDoFo-0.1.3.xcframework.zip",
            checksum: "ae423da429700be8b1d63004542f8aa029102c55b18e4776d13f1674a09e9129"
        )
    ]
)
