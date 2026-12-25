#!/bin/bash
# Builds the Android APK into build/android/BubbleWhale.apk, the same way GitHub does.
# See ci/export.sh for what it needs (Godot export templates, Android SDK, Java 17 and
# the signing key in ~/.gamestudio/).
#
#   tools/export_android.sh
set -euo pipefail
cd "$(dirname "$0")/.."

PLATFORMS=android ../ci/export.sh bubble_whale build/android
mv build/android/BubbleWhale-android.apk build/android/BubbleWhale.apk
du -sh build/android/BubbleWhale.apk
