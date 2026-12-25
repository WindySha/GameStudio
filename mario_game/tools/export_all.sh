#!/bin/bash
# Rebuilds three versions of the game into build/, the same way GitHub does:
#   build/web/            - open in a browser through a web server (see tools/serve_web.sh)
#   build/mac/*.app       - double-click on a Mac
#   build/android/*.apk   - install on an Android phone or tablet
#
# See ci/export.sh for what it needs.
#
#   PLATFORMS="web macos" tools/export_all.sh      only some of the three
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build/packages build/web build/mac build/android
rm -f build/packages/*
PLATFORMS="${PLATFORMS:-web macos android}" ../ci/export.sh mario_game build/packages
if [ -f build/packages/PandaAdventure-web.zip ]; then
	unzip -q -o build/packages/PandaAdventure-web.zip -d build/web
fi
if [ -f build/packages/PandaAdventure-macos.zip ]; then
	rm -rf build/mac/*.app
	unzip -q -o build/packages/PandaAdventure-macos.zip -d build/mac
fi
if [ -f build/packages/PandaAdventure-android.apk ]; then
	mv build/packages/PandaAdventure-android.apk build/android/PandaAdventure.apk
fi
