#!/bin/zsh
# Shows every look of the panel and the pop-up on real glass, captures them and measures the contrast of all text.
# Usage: Tools/audit.sh [0...1]    The Liquid Glass slider, for this run only: 0 is clearest and the default, 1 is tinted.
# Takes about four minutes. Windows appear at the top right, so don't cover them. The terminal needs the Screen
# Recording permission. Runs a copy with its own bundle ID, which leaves Pulp's settings and permissions alone.
set -eu
cd "${0:h}/.."
tint=${1:-0} out=build/audit/$tint
# This ends up in an rm -rf, so it had better be a number.
[[ $tint == (0|1|0.<->) ]] || { echo "The tint is a number from 0 to 1, like 0.5. Not '$tint'."; exit 64; }
xcodebuild -quiet -project Pulp.xcodeproj -scheme Pulp -configuration Debug -derivedDataPath build/audit/derived \
  PRODUCT_BUNDLE_IDENTIFIER=com.marspater.pulp.audit build
swiftc -O Tools/contrast.swift -o build/audit/contrast
rm -rf $out && mkdir -p $out
build/audit/derived/Build/Products/Debug/Pulp.app/Contents/MacOS/Pulp \
  -demo audit -showsDevices YES -playsSounds NO -sendsNotifications NO -NSGlassTintAmount $tint 2>/dev/null |
  while read -r word name rect; do
    # screencapture sometimes needs a second look. Who doesn't.
    if [[ $word == AUDIT ]]; then for _ in 1 2 3; do screencapture -x -R$rect $out/$name.png 2>/dev/null && break; sleep 0.2; done; fi
  done
found=$(ls $out | wc -l | tr -d " ")
[[ $found -eq 90 ]] || { echo "FAIL Only $found of 90 looks were captured. Is the screen locked?"; exit 1; }
build/audit/contrast $out/*.png
