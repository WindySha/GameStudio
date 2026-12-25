#!/bin/bash
# Builds the Android APK into build/android/LanternFox.apk, the same way GitHub does.
# See ci/export.sh for what it needs.
#
#   tools/export_android.sh            release build
#   tools/export_android.sh --debug    debug build (lets "adb shell run-as" write a save
#                                      file with debug switches, see scripts/game.gd)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

if [ "${1:-}" = "--debug" ]; then
	mkdir -p build/android
	touch build/.gdignore
	"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
	# Signed with the key that signs every game, see ci/signing.sh.
	. ../ci/signing.sh
	export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
	export GODOT_ANDROID_KEYSTORE_DEBUG_USER="$GODOT_ANDROID_KEYSTORE_RELEASE_USER"
	export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"
	rm -f build/android/LanternFox-debug.apk
	"$GODOT" --headless --path . --export-debug "Android" build/android/LanternFox-debug.apk >/dev/null 2>&1
	test -s build/android/LanternFox-debug.apk
	du -sh build/android/LanternFox-debug.apk
	exit 0
fi

PLATFORMS=android ../ci/export.sh lantern_fox build/android
mv build/android/LanternFox-android.apk build/android/LanternFox.apk
