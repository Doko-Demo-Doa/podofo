// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "PoDoFo",
    platforms: [ .iOS("16.3"), .macOS("13.3") ],
    products: [ .library(name: "PoDoFo", targets: ["PoDoFo"]) ],
    targets: [
        .binaryTarget(
            name: "PoDoFo",
            url: "https://github.com/Doko-Demo-Doa/podofo/releases/download/v0.1.4/PoDoFo-0.1.4.xcframework.zip",
            checksum: "70cea74927979398f455566a2c6ad65a11f05f985328cf4980e47ee7d8fcbe25"
        )
    ]
)
