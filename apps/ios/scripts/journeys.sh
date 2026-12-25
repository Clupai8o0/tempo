#!/usr/bin/env bash
# Runs the Maestro journeys one after another on a booted simulator that has a Debug build installed.
# Usage: scripts/journeys.sh <simulator udid> [journey ...]   (default: all of them)
# food-photo and pictures need one picture in the simulator's photo library: xcrun simctl addmedia <udid> <file>
set -uo pipefail
source "$(dirname "$0")/env.sh"
UDID="${1:?simulator udid}"
shift
OUT="$BUILD_DIR/journeys"
mkdir -p "$OUT"
cd "$OUT"
if [ $# -eq 0 ]; then
  set -- $(cd "$IOS_DIR/maestro" && for f in *.yaml; do echo "${f%.yaml}"; done)
fi
failed=0
for name in "$@"; do
  if MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$UDID" test "$IOS_DIR/maestro/$name.yaml" > "$OUT/$name.log" 2>&1; then
    echo "ok      $name"
  else
    echo "FAILED  $name ($OUT/$name.log)"
    failed=1
  fi
done
exit $failed
