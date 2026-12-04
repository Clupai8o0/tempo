#!/usr/bin/env bash
# Archive a Release build and upload it to App Store Connect for internal TestFlight.
# Outward-facing: the owner approves each upload (CLAUDE.md), so it refuses to run without --yes.
# Needs TEMPO_IOS_TEAM, the app record for TEMPO_IOS_BUNDLE_ID in App Store Connect, and either
# Xcode signed in to the team account or an App Store Connect API key:
#   ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH (the .p8 file, kept outside the repo)
# The build number is the commit count, so every upload from a newer commit is higher.
set -euo pipefail
source "$(dirname "$0")/env.sh"
[[ "${1:-}" == "--yes" ]] || { echo "Uploads go to App Store Connect. Re-run with --yes once the owner OKs it." >&2; exit 2; }
[[ -n "$TEMPO_IOS_TEAM" ]] || { echo "Set TEMPO_IOS_TEAM" >&2; exit 2; }
"$IOS_DIR/scripts/gen.sh"
BUILD_NUMBER="$(git -C "$IOS_DIR" rev-list --count HEAD)"
ARCHIVE="$BUILD_DIR/Tempo-$BUILD_NUMBER.xcarchive"
AUTH=(-allowProvisioningUpdates)
if [[ -n "${ASC_KEY_ID:-}" ]]; then
  AUTH+=(-authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" -authenticationKeyPath "$ASC_KEY_PATH")
fi
xcodebuild archive -project "$IOS_DIR/Tempo.xcodeproj" -scheme Tempo -configuration Release \
  -destination "generic/platform=iOS" -archivePath "$ARCHIVE" -derivedDataPath "$BUILD_DIR/dd" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" "${AUTH[@]}" -quiet
EXPORT_OPTIONS="$BUILD_DIR/ExportOptions.plist"
sed "s/__TEAM__/$TEMPO_IOS_TEAM/" "$IOS_DIR/scripts/ExportOptions.plist" > "$EXPORT_OPTIONS"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$EXPORT_OPTIONS" \
  -exportPath "$BUILD_DIR/export" "${AUTH[@]}"
echo "Uploaded build $BUILD_NUMBER. It shows in TestFlight after Apple's processing (about 10 to 30 min)."
