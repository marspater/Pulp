#!/bin/zsh
# Shows every look of the panel and the pop-up on real glass, captures them and measures the contrast of all text.
# Usage: Tools/audit.sh [0...1]    The Liquid Glass slider, for this run only: 0 is clearest and the default, 1 is tinted.
# Takes about four minutes. Windows appear at the top right, so don't cover them. The terminal needs the Screen
# Recording permission. Runs a copy with its own bundle ID, which leaves Pulp's settings and permissions alone.
set -eu
cd "${0:h}/.."
tint=${1:-0} out=build/audit/$tint
xcodebuild -quiet -project Pulp.xcodeproj -scheme Pulp -configuration Debug -derivedDataPath build/audit/derived \
  PRODUCT_BUNDLE_IDENTIFIER=com.marspater.pulp.audit build
swiftc -O Tools/contrast.swift -o build/audit/contrast
rm -rf $out && mkdir -p $out
build/audit/derived/Build/Products/Debug/Pulp.app/Contents/MacOS/Pulp \
  -demo audit -showsDevices YES -playsSounds NO -sendsNotifications NO -NSGlassTintAmount $tint 2>/dev/null |
  while read -r word name rect; do
    if [[ $word == AUDIT ]]; then screencapture -x -R$rect $out/$name.png; fi
  done
build/audit/contrast $out/*.png
