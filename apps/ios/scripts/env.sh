# Shared settings for the iOS scripts. Override any of these in the environment.
# TEMPO_IOS_TEAM: the Apple Developer team id (10 characters, Membership page).
# TEMPO_IOS_BUNDLE_ID: the bundle id reserved in Phase 0.
export TEMPO_IOS_TEAM="${TEMPO_IOS_TEAM:-}"
export TEMPO_IOS_BUNDLE_ID="${TEMPO_IOS_BUNDLE_ID:-com.clupai.tempo}"
IOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$IOS_DIR/build"
