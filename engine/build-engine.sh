#!/bin/bash
# Builds the engine for iOS on a Mac with Xcode, and an app without any game code.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
COMMIT=0214fff79f9b8b6e5b45768e2e147558fa4bec27
work="$here/work"; src="$work/vita3k"; build="$work/build"
command -v ccache >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 brew install ccache
command -v ninja >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 brew install ninja
mkdir -p "$work"
if [ ! -d "$src" ]; then
  git init -q "$src"
  git -C "$src" fetch -q --depth 1 https://github.com/vita-recomps/vita3k.git "$COMMIT"
  git -C "$src" checkout -q FETCH_HEAD
  git -C "$src" apply "$here/ios.patch"
  git -C "$src" submodule update -q --init --recursive --depth 1 --jobs 8
  # iOS has no AudioUnit framework of its own: AudioToolbox holds it
  sed -i '' 's/ "-framework AudioUnit"//' "$src/external/ffmpeg/CMakeLists.txt"
fi
xcodebuild -version; cmake --version | head -1
cmake -S "$src" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_SYSTEM_PROCESSOR=arm64 -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DVITA3K_GAMES_ONLY=ON -DVITA3K_DYNARMIC=OFF -DUSE_DISCORD_RICH_PRESENCE=OFF -DUSE_LTO=NEVER -DCAPSTONE_BUILD_MACOS_THIN=ON
# -k 0: go on after an error, so that one run shows all of them
cmake --build "$build" --target ss-delta -- -k 0 2>&1 | tee "$work/build.log"

app="$work/stage/Payload/SSDelta.app"
rm -rf "$work/stage"; mkdir -p "$app" "$here/../out"
cp "$(find "$build/bin" -maxdepth 1 -type f -name 'ss-delta*' ! -name '*.ico' | head -1)" "$app/ss-delta"
cp -R "$build/bin/data" "$build/bin/shaders-builtin" "$build/bin/icons" "$build/bin/COPYING.txt" "$app/"
cp "$build/bin/libMoltenVK.dylib" "$app/"
install_name_tool -id @executable_path/libMoltenVK.dylib "$app/libMoltenVK.dylib"
cp "$here/Info.plist" "$app/Info.plist"
codesign --force --sign - "$app/libMoltenVK.dylib"
codesign --force --sign - --entitlements "$here/../app/App.entitlements" "$app"
(cd "$work/stage" && zip -qry "$here/../out/SSDelta-engine.ipa" Payload)
ls -lh "$here/../out"
