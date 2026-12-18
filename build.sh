#!/usr/bin/env zsh
# Builds the-switcheroo.plugin against the OBS.app on this Mac.
# Headers come from vendor/ (OBS 33.0.1 sources, the matching Qt 6.11.1, and simde),
# which is downloaded on the first run.
set -e # noka: ZC1143

HERE=${0:A:h}
OBS=/Applications/OBS.app/Contents/Frameworks
VENDOR=$HERE/vendor
SRC=$VENDOR/obs-studio
QT=$VENDOR/qt6/lib
OUT=$HERE/build/the-switcheroo.plugin/Contents/MacOS

VERSION=1.0.0
OBS_TAG=33.0.1
SIMDE_TAG=v0.8.2
QT_DEPS=2026-08-26
QT_SHA256=900ac2df4a20c19f58de20f671d63a38591ec99d2c737e1b6f1d529383a37868

if [[ ! -d $OBS ]]; then
  print -r -- "OBS not found at /Applications/OBS.app. Install OBS first." >&2
  exit 1
fi

# Fetch only the headers the plugin compiles against.
if [[ ! -d $SRC ]]; then
  print -r -- "Fetching OBS $OBS_TAG headers..."
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$OBS_TAG" --filter=blob:none --sparse \
    https://github.com/obsproject/obs-studio.git "$SRC"
  git -C "$SRC" sparse-checkout set libobs frontend/api
fi

if [[ ! -d $VENDOR/simde ]]; then
  print -r -- "Fetching simde $SIMDE_TAG..."
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$SIMDE_TAG" --filter=blob:none --sparse \
    https://github.com/simd-everywhere/simde.git $VENDOR/simde
  git -C $VENDOR/simde sparse-checkout set simde
fi

if [[ ! -d $QT ]]; then
  print -r -- "Fetching Qt headers from obs-deps $QT_DEPS..."
  archive=$VENDOR/macos-deps-qt6-$QT_DEPS-arm64.tar.xz
  curl -fsSL -o "$archive" \
    https://github.com/obsproject/obs-deps/releases/download/$QT_DEPS/macos-deps-qt6-$QT_DEPS-arm64.tar.xz
  print -r -- "$QT_SHA256  $archive" | shasum -a 256 -c --quiet
  mkdir -p $VENDOR/qt6
  tar -xJf "$archive" -C $VENDOR/qt6 lib/QtCore.framework lib/QtGui.framework lib/QtWidgets.framework # noka: ZC1159
  rm "${archive:?}"
fi

# libobs expects a CMake-generated obsconfig.h; the plugin needs none of its values.
mkdir -p $HERE/build/include
printf '#pragma once\n#define OBS_RELEASE_CANDIDATE 0\n#define OBS_BETA 0\n' > $HERE/build/include/obsconfig.h

mkdir -p "$OUT"

# Compile with headers from vendor/, then link against the libraries inside OBS.app.
clang++ -std=c++17 -arch arm64 -mmacosx-version-min=13.0 -fPIC -O2 -c \
  -I$HERE/build/include -I$SRC/libobs -I$SRC/frontend/api -I$VENDOR/simde \
  -F$QT \
  $HERE/src/the-switcheroo.cpp -o $HERE/build/the-switcheroo.o

clang++ -arch arm64 -mmacosx-version-min=13.0 -bundle \
  $HERE/build/the-switcheroo.o \
  -F$OBS -framework libobs -framework QtCore -framework QtGui -framework QtWidgets \
  $OBS/obs-frontend-api.dylib \
  -Wl,-rpath,@executable_path/../Frameworks \
  -o $OUT/the-switcheroo

cat > $HERE/build/the-switcheroo.plugin/Contents/Info.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.fharper.the-switcheroo</string>
  <key>CFBundleName</key><string>the-switcheroo</string>
  <key>CFBundleExecutable</key><string>the-switcheroo</string>
  <key>CFBundlePackageType</key><string>BNDL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
</dict>
</plist>
EOF

codesign --force --sign - $HERE/build/the-switcheroo.plugin
print -r -- "Built $HERE/build/the-switcheroo.plugin"
