#!/bin/bash
# Rebuilds all three versions of the game into build/:
#   build/web/            - open in a browser through a web server (see tools/serve_web.sh)
#   build/mac/*.app       - double-click on a Mac
#   build/android/*.apk   - install on an Android phone or tablet
#
# Needs Godot 4.7 with export templates installed. For Android it also needs the
# Android SDK and Java 17 set up in Godot's editor settings.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

mkdir -p build/web build/mac build/android
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== Web"
"$GODOT" --headless --path . --export-release "Web" build/web/index.html >/dev/null 2>&1
test -s build/web/index.wasm

echo "== macOS"
"$GODOT" --headless --path . --export-release "macOS" build/mac/PandaAdventure.zip >/dev/null 2>&1
rm -rf build/mac/*.app
unzip -q -o build/mac/PandaAdventure.zip -d build/mac
ls -d build/mac/*.app >/dev/null

echo "== Android"
# Sign with your own key by setting these three variables before running this script.
# Without them the APK is signed with Godot's local debug key: fine for putting the
# game on your own devices, but not accepted by app stores.
if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/Library/Application Support/Godot/keystores/debug.keystore"
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="androiddebugkey"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="android"
fi
rm -f build/android/PandaAdventure.apk
"$GODOT" --headless --path . --export-release "Android" build/android/PandaAdventure.apk >/dev/null 2>&1
test -s build/android/PandaAdventure.apk

echo
du -sh build/web build/mac/*.app build/android/PandaAdventure.apk
