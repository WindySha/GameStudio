#!/bin/bash
# Builds the Android APK into build/android/DotSpot.apk, the same way GitHub does.
# See ci/export.sh for what it needs (Java, the Android SDK, Godot's export templates).
#
#   tools/export_android.sh
set -euo pipefail
cd "$(dirname "$0")/.."
PLATFORMS=android ../ci/export.sh dot_spot build/android
mv build/android/DotSpot-android.apk build/android/DotSpot.apk
