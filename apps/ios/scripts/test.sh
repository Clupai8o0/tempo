#!/usr/bin/env bash
# CI check: TempoCore tests and benchmarks (swift test), then a simulator build of the app.
# Usage: scripts/test.sh [simulator name]   (default: iPhone 17 Pro)
set -euo pipefail
source "$(dirname "$0")/env.sh"
SIM="${1:-iPhone 17 Pro}"
(cd "$IOS_DIR/TempoCore" && swift test -c release)
"$IOS_DIR/scripts/gen.sh"
xcodebuild -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -configuration Debug \
  -destination "platform=iOS Simulator,name=$SIM" -derivedDataPath "$BUILD_DIR/dd" \
  CODE_SIGNING_ALLOWED=NO build -quiet
echo "OK: TempoCore tests pass, app builds for $SIM"
