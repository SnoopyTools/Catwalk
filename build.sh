#!/bin/sh
# Builds CatWalk.dylib for arm64 iOS. Run on macOS with Xcode installed.
set -e
cd "$(dirname "$0")"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
mkdir -p build
xcrun --sdk iphoneos clang \
  -arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0 \
  -fobjc-arc -O2 -dynamiclib \
  -framework Foundation -framework UIKit -framework QuartzCore -framework CoreGraphics \
  -install_name @rpath/CatWalk.dylib \
  -o build/CatWalk.dylib CatWalk.m
codesign -f -s - build/CatWalk.dylib
echo "Built build/CatWalk.dylib"
