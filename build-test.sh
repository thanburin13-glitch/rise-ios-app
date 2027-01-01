#!/bin/bash
# Builds VitaTest.ipa on a Mac with Xcode. Ad hoc signed: sign it again before installing.
set -euo pipefail
cd "$(dirname "$0")"
rm -rf out stage; mkdir -p out stage/Payload/VitaTest.app
A=stage/Payload/VitaTest.app
CXX=(xcrun --sdk iphoneos clang++ -arch arm64 -miphoneos-version-min=16.0 -std=c++20 -O2 -Wall)
"${CXX[@]}" -fvisibility=hidden -dynamiclib -install_name @executable_path/vt_module.dylib app/module.cpp -o "$A/vt_module.dylib"
"${CXX[@]}" -fobjc-arc app/main.mm app/tests.cpp -framework UIKit -framework Foundation -framework CoreGraphics -framework Metal -o "$A/VitaTest"
cp app/Info.plist "$A/Info.plist"
plutil -lint "$A/Info.plist" app/App.entitlements
codesign --force --sign - "$A/vt_module.dylib"
codesign --force --sign - --entitlements app/App.entitlements "$A"
(cd stage && zip -qry ../out/VitaTest.ipa Payload)
ls -lh out
