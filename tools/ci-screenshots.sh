#!/usr/bin/env bash
# Builds the app for an iPhone simulator, then launches it
# with a few saves and screenshots each screen. Runs on macOS (used by CI).
# The game-rule tests run separately: cd Packages/TycoonCore && swift test
# Usage: tools/ci-screenshots.sh [output-folder]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-screenshots}"
BUNDLE=com.example.TidalTycoon
DERIVED=build/DerivedData
mkdir -p "$OUT"

# Newest iOS runtime, preferring a plain "iPhone NN" model.
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
best = None
for runtime, items in devices.items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(int(x) for x in re.findall(r"\d+", runtime.split(".iOS-")[1]))
    for d in items:
        if d["name"].startswith("iPhone"):
            key = (version, bool(re.fullmatch(r"iPhone \d+", d["name"])), d["name"])
            if best is None or key > best[0]:
                best = (key, d["udid"], d["name"], runtime)
if best:
    print(best[1])
    print(best[2], best[3], file=sys.stderr)
')
echo "Simulator: $UDID"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

echo "::group::Build app"
xcodebuild -project TidalTycoon.xcodeproj -scheme TidalTycoon -destination "id=$UDID" \
  -derivedDataPath "$DERIVED" build CODE_SIGNING_ALLOWED=NO -quiet
echo "::endgroup::"

APP="$DERIVED/Build/Products/Debug-iphonesimulator/TidalTycoon.app"
# The App Store refuses uploads without the privacy manifest, so make sure it's in the bundle.
plutil -lint "$APP/PrivacyInfo.xcprivacy" \
  || { echo "::error::PrivacyInfo.xcprivacy is missing from the app bundle or invalid"; exit 1; }
xcrun simctl install "$UDID" "$APP"
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 2>/dev/null || true

shot() { # name, then launch arguments
  local name=$1; shift
  xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null
  sleep 6
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  sleep 1
  echo "Saved $OUT/$name.png"
}

write_save() { # seconds since last save
  local dir
  dir="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/Library/Application Support"
  mkdir -p "$dir"
  python3 - "$dir/tidal-tycoon-save.json" "$1" <<'PY'
import json, sys, time
path, ago = sys.argv[1], float(sys.argv[2])
json.dump({
    "version": 1, "cash": 2.5e7, "earnedThisTide": 9e8, "earnedAllTime": 1e11, "moonstones": 3,
    "owned": [150, 60, 52, 40, 26, 3, 0, 0],
    "hasManager": [True, True, True, True, False, False, False, False],
    "running": [False] * 8, "progress": [0] * 8, "upgrades": ["kelp1", "shell1"],
    "achievements": ["shells-100", "first-manager", "earn-1m"],
    # Dates are seconds since 2001-01-01, Foundation's default.
    # A chest opened a day ago, on day 2 of a streak: the Build tab shows "Day 3 streak".
    "lastChestOpened": time.time() - 978307200 - 24 * 3600, "chestStreak": 2,
    "lastSaved": time.time() - 978307200 - ago,
}, open(path, "w"))
PY
}

shot 01-new-game
write_save 0;    shot 02-build -startTab build
write_save 0;    shot 03-managers -startTab managers
write_save 0;    shot 04-upgrades -startTab upgrades
write_save 0;    shot 05-high-tide -startTab tide
write_save 7200; shot 06-welcome-back
write_save 0;    shot 07-achievements -openSheet achievements
write_save 0;    shot 08-settings -openSheet settings
