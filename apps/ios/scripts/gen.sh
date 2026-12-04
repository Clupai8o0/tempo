#!/usr/bin/env bash
# Generate Tempo.xcodeproj from project.yml (needs: brew install xcodegen).
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$IOS_DIR"
xcodegen generate --spec project.yml --quiet
echo "Generated $IOS_DIR/Tempo.xcodeproj (bundle id $TEMPO_IOS_BUNDLE_ID, team ${TEMPO_IOS_TEAM:-unset})"
