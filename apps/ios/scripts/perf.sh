#!/usr/bin/env bash
# Launch budget check: runs the launch UI tests (Release build) on a device or simulator.
# On a real iPhone this is the gate before every TestFlight upload (docs/21): a pass writes
# build/perf-pass-<commit>, and scripts/testflight.sh refuses to upload a commit without one.
#   scripts/perf.sh                      simulator smoke run (numbers are not judged)
#   scripts/perf.sh <device udid>        real iPhone; needs TEMPO_IOS_TEAM and a registered device
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$BUILD_DIR"
"$IOS_DIR/scripts/gen.sh"
if [[ $# -ge 1 ]]; then
  [[ -n "$TEMPO_IOS_TEAM" ]] || { echo "Set TEMPO_IOS_TEAM for a device run" >&2; exit 2; }
  DEST="platform=iOS,id=$1"
  # The gate stamp names the commit tested, so the tree must be clean and stay on it.
  [[ -z "$(git -C "$IOS_DIR" status --porcelain -- .)" ]] || { echo "Commit apps/ios first; the device gate stamps a commit" >&2; exit 2; }
  COMMIT="$(git -C "$IOS_DIR" rev-parse HEAD)"
  SIGN=(-allowProvisioningUpdates)
else
  DEST="platform=iOS Simulator,name=iPhone 17 Pro"
  SIGN=()
fi
RESULT="$BUILD_DIR/perf-$(date +%Y%m%d-%H%M%S).xcresult"
LOG="$BUILD_DIR/perf.log"
set +e
xcodebuild test -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -destination "$DEST" \
  -derivedDataPath "$BUILD_DIR/dd" -resultBundlePath "$RESULT" ${SIGN[@]+"${SIGN[@]}"} > "$LOG" 2>&1
STATUS=$?
set -e
grep -E 'TEMPO_LAUNCH_MS|Test Case .* (passed|failed)|average:|error:' "$LOG" || true
if [[ $STATUS -ne 0 ]]; then
  echo "FAILED (xcodebuild exit $STATUS): see $LOG" >&2
  exit 1
fi
echo "Result bundle: $RESULT"
if [[ $# -ge 1 ]]; then
  if [[ "$(git -C "$IOS_DIR" rev-parse HEAD)" == "$COMMIT" && -z "$(git -C "$IOS_DIR" status --porcelain -- .)" ]]; then
    { echo "device $1"; grep TEMPO_LAUNCH_MS "$LOG" | head -1; date; } > "$BUILD_DIR/perf-pass-$COMMIT"
    echo "Device gate passed for $COMMIT"
  else
    echo "Device run passed, but HEAD or apps/ios changed during the run, so no gate stamp was written." >&2
    exit 1
  fi
fi
