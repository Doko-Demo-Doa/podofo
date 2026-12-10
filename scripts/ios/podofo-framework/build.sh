#!/bin/bash
# Compiles the Objective-C++ bridging layer (src/wrapper/ios/*.mm) for all 3
# iOS slices, combines each slice's bridge objects + PoDoFo + every
# dependency's static lib into one static archive per slice (mirroring
# scripts/android/podofo-aar/build.sh's whole-archive .so link, but as a
# static lib instead of a shared one — no equivalent of Android's separate
# libc++_shared.so copy step is needed here since libc++ on Apple platforms
# is a system library, not something bundled), lipos the two simulator
# slices together, wraps each platform in a static PoDoFo.framework and
# assembles the final PoDoFo.xcframework.
#
# Usage: build.sh <ORGANIZED_LIBS_DIR> <BRIDGE_SRC_DIR> <OUTPUT_DIR>
#   ORGANIZED_LIBS_DIR: output of organize_libs.sh (per-slice lib/+include/)
#   BRIDGE_SRC_DIR: src/wrapper/ios
#   OUTPUT_DIR: where PoDoFo.xcframework (and intermediate per-slice
#               artifacts) are written

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common.sh"

ORGANIZED_LIBS_DIR="$1"
BRIDGE_SRC_DIR="$2"
OUTPUT_DIR="$3"

if [ -z "$ORGANIZED_LIBS_DIR" ] || [ ! -d "$ORGANIZED_LIBS_DIR" ]; then
    echo "Error: ORGANIZED_LIBS_DIR argument missing or not found"
    echo "Usage: $0 <ORGANIZED_LIBS_DIR> <BRIDGE_SRC_DIR> <OUTPUT_DIR>"
    exit 1
fi
if [ -z "$BRIDGE_SRC_DIR" ] || [ ! -d "$BRIDGE_SRC_DIR" ]; then
    echo "Error: BRIDGE_SRC_DIR argument missing or not found"
    echo "Usage: $0 <ORGANIZED_LIBS_DIR> <BRIDGE_SRC_DIR> <OUTPUT_DIR>"
    exit 1
fi
if [ -z "$OUTPUT_DIR" ]; then
    echo "Error: OUTPUT_DIR argument missing"
    echo "Usage: $0 <ORGANIZED_LIBS_DIR> <BRIDGE_SRC_DIR> <OUTPUT_DIR>"
    exit 1
fi

rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"

# Bridge headers exposed to consumers — everything except the internal-only
# ones (PoDoFoInternal.h pulls in <podofo/podofo.h>/C++ types and must never
# reach a plain Objective-C or Swift consumer).
PUBLIC_HEADERS=()
for h in "$BRIDGE_SRC_DIR"/*.h; do
    base="$(basename "$h")"
    if [ "$base" != "PoDoFoInternal.h" ]; then
        PUBLIC_HEADERS+=("$h")
    fi
done

# 1. Compile the bridge for each slice, then combine with PoDoFo + every
#    dependency's static lib into one static archive per slice.
for SLICE in "${IOS_SLICES[@]}"; do
    echo "=== Compiling bridge for $SLICE ==="

    ios_slice_env "$SLICE"

    OBJ_DIR="$OUTPUT_DIR/obj/$SLICE"
    mkdir -p "$OBJ_DIR"

    OBJS=()
    for src in "$BRIDGE_SRC_DIR"/*.mm; do
        obj="$OBJ_DIR/$(basename "${src%.mm}").o"
        # $CXX (not a literal clang++) — already ccache-wrapped by
        # ios_slice_env above.
        $CXX -c -fobjc-arc -fmodules -std=c++17 -stdlib=libc++ \
            $CFLAGS_ARCH -O2 \
            -I "$ORGANIZED_LIBS_DIR/$SLICE/include" \
            -I "$BRIDGE_SRC_DIR" \
            -o "$obj" "$src"
        OBJS+=("$obj")
    done

    echo "=== Combining static libs for $SLICE ==="
    SLICE_LIB_DIR="$OUTPUT_DIR/slice/$SLICE"
    mkdir -p "$SLICE_LIB_DIR"
    # /usr/bin/libtool explicitly, not a bare `libtool`: common.sh prepends
    # Homebrew's GNU libtool (needed for libxml2's autogen.sh) onto PATH,
    # and GNU libtool has no `-static` mode at all ("unrecognised option")
    # — only Apple's own libtool does, so this must bypass the PATH lookup.
    /usr/bin/libtool -static -o "$SLICE_LIB_DIR/libPoDoFo.a" \
        "$ORGANIZED_LIBS_DIR/$SLICE/lib/"*.a \
        "${OBJS[@]}"
done

# 2. Wrap each platform's archive in a static PoDoFo.framework. A library
#    XCFramework would have Xcode copy its Headers/ (module.modulemap
#    included) into $(BUILT_PRODUCTS_DIR)/include, colliding with any other
#    library XCFramework doing the same (e.g. React Native's
#    ReactNativeHeaders.xcframework: "Multiple commands produce
#    .../include/module.modulemap"). A framework keeps its headers and
#    modulemap inside its own bundle. The two simulator slices are lipo'd
#    together; the device slice stays single-arch.
echo "=== Assembling platform frameworks ==="

# Explicit header list rather than an umbrella header: the C++ headers
# under Headers/podofo/ must stay outside the module (they can't be
# imported by ObjC/Swift), which an umbrella header would warn about.
# The explicit "link framework" is needed because any "link" declaration
# disables clang's implicit framework autolinking.
MODULE_HEADERS=""
for h in "${PUBLIC_HEADERS[@]}"; do
    MODULE_HEADERS+="    header \"$(basename "$h")\""$'\n'
done

make_framework() {
    local FW_DIR="$1"
    local PLATFORM_NAME="$2"
    mkdir -p "$FW_DIR/Headers" "$FW_DIR/Modules"

    # PoDoFo's C++ headers ship for C++ consumers (#include <PoDoFo/podofo/podofo.h>):
    # they include each other with relative paths, so they resolve in place.
    cp -r "$ORGANIZED_LIBS_DIR/ios-arm64/include/"* "$FW_DIR/Headers/"
    cp "${PUBLIC_HEADERS[@]}" "$FW_DIR/Headers/"

    cat > "$FW_DIR/Modules/module.modulemap" << EOF
framework module PoDoFo {
${MODULE_HEADERS}    export *
    link framework "PoDoFo"
    link "c++"
}
EOF

    cat > "$FW_DIR/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>PoDoFo</string>
    <key>CFBundleIdentifier</key>
    <string>com.podofo.PoDoFo</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PoDoFo</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>${PLATFORM_NAME}</string>
    </array>
    <key>MinimumOSVersion</key>
    <string>${MIN_IOS_VERSION}</string>
</dict>
</plist>
EOF
}

DEVICE_FW="$OUTPUT_DIR/platform/ios-arm64/PoDoFo.framework"
SIM_FW="$OUTPUT_DIR/platform/ios-simulator/PoDoFo.framework"
make_framework "$DEVICE_FW" iPhoneOS
make_framework "$SIM_FW" iPhoneSimulator

cp "$OUTPUT_DIR/slice/ios-arm64/libPoDoFo.a" "$DEVICE_FW/PoDoFo"
lipo -create \
    "$OUTPUT_DIR/slice/ios-arm64-simulator/libPoDoFo.a" \
    "$OUTPUT_DIR/slice/ios-x86_64-simulator/libPoDoFo.a" \
    -output "$SIM_FW/PoDoFo"

# 3. Assemble the XCFramework.
echo "=== Creating XCFramework ==="
rm -rf "$OUTPUT_DIR/PoDoFo.xcframework"
xcodebuild -create-xcframework \
    -framework "$DEVICE_FW" \
    -framework "$SIM_FW" \
    -output "$OUTPUT_DIR/PoDoFo.xcframework"

rm -rf "$OUTPUT_DIR/obj" "$OUTPUT_DIR/slice"

echo "PoDoFo.xcframework created at $OUTPUT_DIR/PoDoFo.xcframework"
