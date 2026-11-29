#!/bin/bash
# Installs the simulator build and captures each main screen in screenshot mode (fictional sample data).
# Usage: scripts/ci/screenshots.sh <simulator-udid> <path/to/NeedleDrop.app> <output-dir>
set -euo pipefail

UDID="$1"
APP="$2"
OUT="$3"
mkdir -p "$OUT"
BUNDLE=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$UDID" "$APP"

capture() {
  local name="$1" screen="$2" appearance="${3:-light}" wait="${4:-12}"
  xcrun simctl ui "$UDID" appearance "$appearance"
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE" -demoScreen "$screen" >/dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot --type=png "$OUT/$name.png" >/dev/null 2>&1
  echo "captured $name"
}

capture 00-warmup listen light 25   # first launch is slow on a cold simulator
rm -f "$OUT/00-warmup.png"
capture 01-listen listen
capture 02-song song
capture 03-remember remember
capture 04-history history
capture 05-settings settings
capture 06-song-dark song dark
capture 07-listen-dark listen dark
ls -la "$OUT"
