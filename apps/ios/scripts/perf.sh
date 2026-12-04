#!/usr/bin/env bash
# Launch budget check: runs the launch UI tests (Release build) on a device or simulator.
# On a real iPhone this is the gate before every TestFlight upload (docs/21).
#   scripts/perf.sh                      simulator smoke run (numbers are not judged)
#   scripts/perf.sh <device udid>        real iPhone; needs TEMPO_IOS_TEAM and a registered device
set -euo pipefail
source "$(dirname "$0")/env.sh"
"$IOS_DIR/scripts/gen.sh"
if [[ $# -ge 1 ]]; then
  [[ -n "$TEMPO_IOS_TEAM" ]] || { echo "Set TEMPO_IOS_TEAM for a device run" >&2; exit 2; }
  DEST="platform=iOS,id=$1"
  SIGN=(-allowProvisioningUpdates)
else
  DEST="platform=iOS Simulator,name=iPhone 17 Pro"
  SIGN=()
fi
RESULT="$BUILD_DIR/perf-$(date +%Y%m%d-%H%M%S).xcresult"
xcodebuild test -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -destination "$DEST" \
  -derivedDataPath "$BUILD_DIR/dd" -resultBundlePath "$RESULT" ${SIGN[@]+"${SIGN[@]}"} 2>&1 \
  | tee "$BUILD_DIR/perf.log" | grep -E 'TEMPO_LAUNCH_MS|Test Case .* (passed|failed)|average:|error:' || true
grep -q 'TEST SUCCEEDED' "$BUILD_DIR/perf.log" || { echo "FAILED: see $BUILD_DIR/perf.log" >&2; exit 1; }
echo "Result bundle: $RESULT"
