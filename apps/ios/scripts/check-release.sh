#!/usr/bin/env bash
# Builds what people get (Release) and fails if it could reach the network or read the whole photo library.
# Keeps the "Data not collected" promise checkable until sign-in ships (D45, docs/01).
# The camera and the system's own photo picker are allowed: progress pictures use them and stay on the phone (D46).
set -euo pipefail
source "$(dirname "$0")/env.sh"
"$IOS_DIR/scripts/gen.sh"
xcodebuild -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath "$BUILD_DIR/dd" ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO build -quiet
APP="$BUILD_DIR/dd/Build/Products/Release-iphonesimulator/Tempo.app"
bad=0
if nm -u "$APP/Tempo" | grep -E "URLSession|NSURLConnection|CFNetwork|nw_connection|PHPhotoLibrary|PHAsset|PHImageManager"; then
  echo "FAILED: the release build uses the symbols above"
  bad=1
fi
if otool -L "$APP/Tempo" | grep -E "/Photos\.framework|CFNetwork|Network\.framework"; then
  echo "FAILED: the release build links the frameworks above"
  bad=1
fi
# Saving a receipt from the share sheet needs leave to add one picture; that cannot read any.
if plutil -p "$APP/Info.plist" | grep "UsageDescription" | grep -v "NSPhotoLibraryAddUsageDescription\|NSCameraUsageDescription"; then
  echo "FAILED: the release build asks for the permissions above"
  bad=1
fi
if strings "$APP/Tempo" | grep -E "api\.tempo\.clupai|/api/food"; then
  echo "FAILED: the release build knows a server address"
  bad=1
fi
[ $bad -eq 0 ] && echo "OK: no network and no photo library access; $(du -sh "$APP" | cut -f1) on disk"
exit $bad
