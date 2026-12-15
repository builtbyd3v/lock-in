#!/bin/bash
# Archives a release build and uploads it to App Store Connect for TestFlight.
# Run it on the Mac in a normal login session, like ship.sh.
# Usage: scripts/testflight.sh
cd "$(dirname "$0")/.." || exit 1
mkdir -p build
archive=build/LockIn.xcarchive
rm -rf "$archive"
xcodebuild -project LockIn.xcodeproj -scheme LockIn -configuration Release -destination "generic/platform=iOS" \
  -archivePath "$archive" -allowProvisioningUpdates archive > build/archive.log 2>&1
grep -E "rror:|ARCHIVE|errSec" build/archive.log | sort -u | head -20
grep -q "ARCHIVE SUCCEEDED" build/archive.log || exit 1
manifests=$(find "$archive/Products/Applications/LockIn.app" -name PrivacyInfo.xcprivacy | wc -l | tr -d ' ')
echo "privacy manifests: $manifests of 5"
[ "$manifests" = 5 ] || exit 1
xcodebuild -exportArchive -archivePath "$archive" -exportPath build/testflight \
  -exportOptionsPlist Config/TestFlight.plist -allowProvisioningUpdates > build/upload.log 2>&1
status=$?
grep -E "rror|arning|EXPORT|pload" build/upload.log | sort -u | head -30
exit $status
