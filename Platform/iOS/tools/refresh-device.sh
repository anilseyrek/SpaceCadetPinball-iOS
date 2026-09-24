#!/usr/bin/env bash
#
# Keep a free-provisioned build alive on your iPhone.
#
# Free (personal team) provisioning profiles expire after 7 days, after which the
# app refuses to launch. This re-signs the app with a freshly minted profile and
# reinstalls it in place (an upgrade, so high scores and settings are kept).
#
# It is designed to be run often by launchd (see install-refresh-agent.sh): it
# does nothing until the installed profile is within SCP_REFRESH_DAYS_LEFT days of
# expiry, so frequent runs are cheap and give automatic retries whenever the
# phone happens to be out of reach.
#
# Required environment:
#   SCP_DEV_TEAM    Apple development team id (Xcode > Settings > Accounts)
#   SCP_DEVICE      device UDID or name        (xcrun devicectl list devices)
#   SCP_BUNDLE_ID   bundle id of the installed app
# Optional:
#   SCP_REFRESH_DAYS_LEFT  refresh once this few days remain (default 3, ~day 4)
#   SCP_FORCE=1            refresh now, regardless of the schedule
#
# Logs: ~/Library/Logs/SpaceCadetPinball-refresh.log

set -uo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

: "${SCP_DEV_TEAM:?SCP_DEV_TEAM is required}"
: "${SCP_DEVICE:?SCP_DEVICE is required}"
: "${SCP_BUNDLE_ID:?SCP_BUNDLE_ID is required}"
DAYS_LEFT_TRIGGER="${SCP_REFRESH_DAYS_LEFT:-3}"

REPO="$(cd "$(dirname "$0")/../../.." && pwd)"
PROJECT="$REPO/build-ios-device/SpaceCadetPinball.xcodeproj"
# Release keeps this separate from the simulator's bin/Debug output, which would
# otherwise overwrite the device .app between runs.
APP="$REPO/bin/Release/SpaceCadetPinball.app"
PROFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
STATE_DIR="$HOME/Library/Application Support/SpaceCadetPinball-iOS"
STATE="$STATE_DIR/installed-profile-expiry"
LOG="$HOME/Library/Logs/SpaceCadetPinball-refresh.log"
BUILD_LOG="$HOME/Library/Logs/SpaceCadetPinball-refresh-build.log"
mkdir -p "$STATE_DIR" "$(dirname "$LOG")"

log()    { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" >> "$LOG"; }
notify() { osascript -e "display notification \"$1\" with title \"Space Cadet Pinball\"" >/dev/null 2>&1 || true; }
fail()   { log "FAILED: $1"; notify "Refresh failed: $1"; exit 1; }

# Expiry of a .mobileprovision, as epoch seconds.
profile_expiry() {
	local d
	d=$(security cms -D -i "$1" 2>/dev/null | plutil -extract ExpirationDate raw -o - - 2>/dev/null) || return 1
	date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$d" +%s 2>/dev/null
}

now=$(date +%s)

# 1. Is a refresh due? Stay silent if not - this runs every few hours.
if [ "${SCP_FORCE:-0}" != "1" ] && [ -f "$STATE" ]; then
	expiry=$(cat "$STATE")
	if [ $(( expiry - now )) -gt $(( DAYS_LEFT_TRIGGER * 86400 )) ]; then
		exit 0
	fi
	log "refresh due: profile expires in $(( (expiry - now) / 3600 ))h"
elif [ "${SCP_FORCE:-0}" = "1" ]; then
	log "refresh forced"
else
	log "refresh due: no record of a previous install"
fi

# 2. Is the phone reachable (cable or network)? If not, retry on the next run.
if ! xcrun devicectl device info details --device "$SCP_DEVICE" --timeout 20 >/dev/null 2>&1; then
	log "device not reachable, will retry"
	if [ -f "$STATE" ] && [ $(( $(cat "$STATE") - now )) -lt 86400 ]; then
		notify "Expires within a day and your iPhone isn't reachable. Unlock it near the Mac."
	fi
	exit 0
fi

# 3. Drop Xcode's cached profile for this app, so signing mints a fresh 7-day one.
#    Left in place, a still-valid profile is simply reused and the expiry does
#    not move - the app would still die on the original date.
if [ -d "$PROFILES" ]; then
	for f in "$PROFILES"/*.mobileprovision; do
		[ -e "$f" ] || continue
		if security cms -D -i "$f" 2>/dev/null | grep -qF ".$SCP_BUNDLE_ID</string>"; then
			log "removing cached profile $(basename "$f")"
			rm -f "$f"
		fi
	done
fi

# 4. Build and sign.
log "building"
if ! xcodebuild -project "$PROJECT" -scheme SpaceCadetPinball -configuration Release \
		-destination 'generic/platform=iOS' -allowProvisioningUpdates \
		DEVELOPMENT_TEAM="$SCP_DEV_TEAM" PRODUCT_BUNDLE_IDENTIFIER="$SCP_BUNDLE_ID" \
		IPHONEOS_DEPLOYMENT_TARGET=15.0 \
		build > "$BUILD_LOG" 2>&1; then
	# Report the real cause; signing is only one of several ways this fails.
	first_error=$(grep -m1 -E "error:" "$BUILD_LOG" | sed 's/.*error: //' | cut -c1-160)
	if grep -qiE "sign|provision|account|team" <<< "$first_error"; then
		fail "signing: $first_error - try Xcode > Settings > Accounts and sign in again"
	fi
	fail "build: ${first_error:-see $BUILD_LOG}"
fi

# 5. Confirm we built the right app with a renewed profile. A bundle id mismatch
#    would install a second copy alongside the real one (losing its data) and use
#    up one of the free account's limited App IDs.
[ -f "$APP/embedded.mobileprovision" ] || fail "built app has no provisioning profile"
built_id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist" 2>/dev/null)
[ "$built_id" = "$SCP_BUNDLE_ID" ] || fail "built bundle id is '$built_id', expected '$SCP_BUNDLE_ID'"
new_expiry=$(profile_expiry "$APP/embedded.mobileprovision") || fail "could not read the new profile"
hours=$(( (new_expiry - now) / 3600 ))
log "new profile expires $(date -r "$new_expiry" '+%Y-%m-%d %H:%M') (${hours}h)"
if [ "$hours" -lt 144 ]; then
	log "WARNING: profile was not renewed"
	notify "Warning: profile was not renewed (expires in ${hours}h)."
fi

# 6. Install in place - an upgrade, so app data is kept.
if ! xcrun devicectl device install app --device "$SCP_DEVICE" "$APP" >> "$BUILD_LOG" 2>&1; then
	fail "install failed - is the iPhone unlocked?"
fi
echo "$new_expiry" > "$STATE"
log "installed, good until $(date -r "$new_expiry" '+%Y-%m-%d %H:%M')"
notify "Refreshed on your iPhone - good until $(date -r "$new_expiry" '+%b %d')."
