#!/bin/bash
# Builds, signs and installs on an iPhone. Run it on the Mac in a normal login session:
# over SSH the keychain is locked and signing fails with errSecInternalComponent.
# Usage: scripts/ship.sh <device UDID>   (list them: xcrun devicectl list devices)
cd "$(dirname "$0")/.." || exit 1
device=${1:?device UDID}
mkdir -p build
xcodebuild -project LockIn.xcodeproj -scheme LockIn -destination "platform=iOS,id=$device" \
  -derivedDataPath build -allowProvisioningUpdates build > build/ship.log 2>&1
grep -E "rror:|BUILD|errSec" build/ship.log | sort -u | head -20
grep -q "BUILD SUCCEEDED" build/ship.log || exit 1
xcrun devicectl device install app --device "$device" build/Build/Products/Debug-iphoneos/LockIn.app
