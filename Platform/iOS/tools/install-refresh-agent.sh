#!/usr/bin/env bash
#
# Register refresh-device.sh with launchd so a free-provisioned build keeps
# working on your iPhone without you thinking about it.
#
#   Platform/iOS/tools/install-refresh-agent.sh <team-id> <device-udid> <bundle-id>
#   Platform/iOS/tools/install-refresh-agent.sh --uninstall
#
# The agent checks every 6 hours and at login, and only re-signs + reinstalls
# once the profile is ~3 days from expiry (around day 4 of 7). The Mac must be
# awake and the iPhone reachable (cable, or Wi-Fi with "Connect via network"
# enabled in Xcode > Window > Devices and Simulators) at some point in that window.

set -euo pipefail

LABEL="com.spacecadetpinball.ios.refresh"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SCRIPT="$(cd "$(dirname "$0")" && pwd)/refresh-device.sh"
DOMAIN="gui/$(id -u)"

if [ "${1:-}" = "--uninstall" ]; then
	launchctl bootout "$DOMAIN" "$PLIST" 2>/dev/null || true
	rm -f "$PLIST"
	echo "Removed $LABEL"
	exit 0
fi

if [ $# -ne 3 ]; then
	sed -n '5,8p' "$0"
	exit 1
fi
TEAM="$1" DEVICE="$2" BUNDLE="$3"

mkdir -p "$(dirname "$PLIST")" "$HOME/Library/Logs"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>/bin/bash</string>
		<string>$SCRIPT</string>
	</array>
	<key>EnvironmentVariables</key>
	<dict>
		<key>SCP_DEV_TEAM</key>
		<string>$TEAM</string>
		<key>SCP_DEVICE</key>
		<string>$DEVICE</string>
		<key>SCP_BUNDLE_ID</key>
		<string>$BUNDLE</string>
	</dict>
	<key>StartInterval</key>
	<integer>21600</integer>
	<key>RunAtLoad</key>
	<true/>
	<key>StandardOutPath</key>
	<string>$HOME/Library/Logs/SpaceCadetPinball-refresh-agent.log</string>
	<key>StandardErrorPath</key>
	<string>$HOME/Library/Logs/SpaceCadetPinball-refresh-agent.log</string>
</dict>
</plist>
EOF

launchctl bootout "$DOMAIN" "$PLIST" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$PLIST"
echo "Installed $LABEL - checks every 6h, refreshes ~day 4 of 7."
echo "Log: ~/Library/Logs/SpaceCadetPinball-refresh.log"
