#!/bin/bash
# Builds the Android APK into build/android/RiddleCastle.apk.
#
# Needs Godot 4.7 with export templates installed, plus the Android SDK and Java 17
# set up in Godot's editor settings (Editor Settings > Export > Android).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

mkdir -p build/android
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

# Sign with your own key by setting these three variables before running this script.
# Without them the APK is signed with Godot's local debug key: fine for installing on
# your own phones and tablets, but not accepted by app stores.
if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/Library/Application Support/Godot/keystores/debug.keystore"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="androiddebugkey"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="android"
fi
rm -f build/android/RiddleCastle.apk
"$GODOT" --headless --path . --export-release "Android" build/android/RiddleCastle.apk >/dev/null 2>&1
test -s build/android/RiddleCastle.apk
du -sh build/android/RiddleCastle.apk
