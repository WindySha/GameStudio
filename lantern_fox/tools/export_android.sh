#!/bin/bash
# Builds the Android APK into build/android/LanternFox.apk.
#
# Needs Godot 4.7 with export templates installed, plus the Android SDK and Java 17
# set up in Godot's editor settings (Editor Settings > Export > Android).
#
#   tools/export_android.sh            release build
#   tools/export_android.sh --debug    debug build (lets "adb shell run-as" write a save
#                                      file with debug switches, see scripts/game.gd)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
KEY="$HOME/Library/Application Support/Godot/keystores/debug.keystore"

mkdir -p build/android
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

if [ "${1:-}" = "--debug" ]; then
	export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-$KEY}"
	export GODOT_ANDROID_KEYSTORE_DEBUG_USER="${GODOT_ANDROID_KEYSTORE_DEBUG_USER:-androiddebugkey}"
	export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD:-android}"
	rm -f build/android/LanternFox-debug.apk
	"$GODOT" --headless --path . --export-debug "Android" build/android/LanternFox-debug.apk >/dev/null 2>&1
	test -s build/android/LanternFox-debug.apk
	du -sh build/android/LanternFox-debug.apk
	exit 0
fi

# Sign with your own key by setting these three variables before running this script.
# Without them the APK is signed with Godot's local debug key: fine for installing on
# your own phones and tablets, but not accepted by app stores.
if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="androiddebugkey"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="android"
fi
rm -f build/android/LanternFox.apk
"$GODOT" --headless --path . --export-release "Android" build/android/LanternFox.apk >/dev/null 2>&1
test -s build/android/LanternFox.apk
du -sh build/android/LanternFox.apk
