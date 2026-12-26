#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
booth_check_root="$(pwd)/.build/workflow-check"
booth_check_app="$booth_check_root/WorkflowCheck.app"
mkdir -p "$booth_check_app"
booth_check_sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
booth_check_target="$(uname -m)-apple-ios18.0-simulator"
xcrun swiftc -emit-library -emit-module -parse-as-library -swift-version 6 \
  -sdk "$booth_check_sdk" -target "$booth_check_target" -module-name BoothCore Sources/BoothCore/*.swift \
  -emit-module-path "$booth_check_root/BoothCore.swiftmodule" \
  -Xlinker -install_name -Xlinker @rpath/libBoothCore.dylib -o "$booth_check_app/libBoothCore.dylib"
xcrun swiftc -parse-as-library -swift-version 6 -default-isolation MainActor \
  -sdk "$booth_check_sdk" -target "$booth_check_target" \
  -I "$booth_check_root" -L "$booth_check_app" -lBoothCore -Xlinker -rpath -Xlinker @executable_path \
  PhotoBooth/App/BoothModel.swift PhotoBooth/Camera/USBTransport.swift \
  PhotoBooth/Imaging/PhotoRenderer.swift PhotoBooth/Printing/AirPrinter.swift scripts/check-booth-workflows.swift \
  -o "$booth_check_app/WorkflowCheck"
cp -R PhotoBooth/Resources/Templates "$booth_check_app/"
cat > "$booth_check_app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.local.booth-workflow-check</string>
<key>CFBundleExecutable</key><string>WorkflowCheck</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
xcrun simctl spawn booted "$booth_check_app/WorkflowCheck"
