#!/usr/bin/env bash
# Builds what people get (Release) and fails if it could send anything but workouts (docs/24), talk to anyone but
# Tempo's server, or read the whole photo library.
# The camera and the system's own photo picker are allowed: progress pictures use them and stay on the phone (D46).
set -euo pipefail
source "$(dirname "$0")/env.sh"
"$IOS_DIR/scripts/gen.sh"
xcodebuild -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -configuration Release \
  -destination "generic/platform=iOS Simulator" -derivedDataPath "$BUILD_DIR/dd" ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO build -quiet
APP="$BUILD_DIR/dd/Build/Products/Release-iphonesimulator/Tempo.app"
bad=0
if nm -u "$APP/Tempo" | grep -E "NSURLConnection|nw_connection|WKWebView|PHPhotoLibrary|PHAsset|PHImageManager"; then
  echo "FAILED: the release build uses the symbols above"
  bad=1
fi
if otool -L "$APP/Tempo" | grep -E "/(Photos|WebKit|Network)\.framework"; then
  echo "FAILED: the release build links the frameworks above"
  bad=1
fi
# Saving a receipt from the share sheet needs leave to add one picture; that cannot read any.
if plutil -p "$APP/Info.plist" | grep "UsageDescription" | grep -v "NSPhotoLibraryAddUsageDescription\|NSCameraUsageDescription"; then
  echo "FAILED: the release build asks for the permissions above"
  bad=1
fi
# One server, and none of the paths that would send food or photos to it.
if strings "$APP/Tempo" | grep -oE "https?://[A-Za-z0-9._:-]+" | sort -u | grep -vx "https://api.tempo.clupai.com"; then
  echo "FAILED: the release build knows the addresses above"
  bad=1
fi
if strings "$APP/Tempo" | grep -E "food/read|machines/read|demo-server"; then
  echo "FAILED: the release build has the debug-only paths above"
  bad=1
fi
if plutil -p "$APP/Info.plist" | grep -E "NSAppTransportSecurity|NSAllows"; then
  echo "FAILED: the release build allows connections without HTTPS"
  bad=1
fi
[ $bad -eq 0 ] && echo "OK: only Tempo's server, and no photo library access; $(du -sh "$APP" | cut -f1) on disk"
exit $bad
