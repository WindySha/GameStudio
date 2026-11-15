#!/bin/bash
# Exports one game for Android, macOS, Linux and Web. Never opens a window.
#
#   ci/export.sh <game folder> <package name> [output folder]
#   ci/export.sh riddle_castle RiddleCastle dist
#
# Result, in the output folder (default: dist/):
#   <name>-android.apk            install with adb, or open it on the phone
#   <name>-macos.zip              unzip and open the .app
#   <name>-linux-x86_64.tar.gz    unpack and run <name>.x86_64
#   web/<name>/                   a static site: serve the folder with any web server
#
# PLATFORMS="android web" limits the export to some of the four.
#
# Needs Godot 4.7 (GODOT=/path/to/godot, default "godot") with its export templates.
# Android also needs the Android SDK and Java 17 set in Godot's editor settings; on the
# GitHub runner ci/install_godot.sh takes care of all of that.
#
# Android signing. The APK is signed with the first of these that is set:
#   1. GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD   (a keystore file)
#   2. ANDROID_KEYSTORE_BASE64 / ANDROID_KEYSTORE_USER / ANDROID_KEYSTORE_PASSWORD
#      (the same, with the file base64-encoded: this is how the GitHub secrets arrive)
#   3. ci/debug.keystore, the public debug key of this repository. Good for installing
#      on your own devices, not accepted by app stores.
set -euo pipefail

if [ $# -lt 2 ]; then
	echo "usage: ci/export.sh <game folder> <package name> [output folder]" >&2
	exit 2
fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/$1"
NAME="$2"
OUT="${3:-dist}"
GODOT="${GODOT:-godot}"
PLATFORMS="${PLATFORMS:-android macos linux web}"

if [ ! -f "$PROJECT/project.godot" ]; then
	echo "no Godot project in $PROJECT" >&2
	exit 2
fi
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Godot can sit idle forever after an error (a script that does not parse, for example),
# so every call gets a time limit where the system has one.
run_godot() {
	local limit="$1"
	shift
	if command -v timeout >/dev/null 2>&1; then
		timeout "$limit" "$GODOT" --headless --path "$PROJECT" "$@"
	else
		"$GODOT" --headless --path "$PROJECT" "$@"
	fi
}

# export_preset <preset name> <output file>
export_preset() {
	local preset="$1" file="$2" log="$WORK/$1.log"
	echo "== $NAME: $preset"
	mkdir -p "$(dirname "$file")"
	rm -f "$file"
	if ! run_godot 900 --export-release "$preset" "$file" >"$log" 2>&1 || [ ! -s "$file" ]; then
		cat "$WORK/import.log" "$log"
		echo "$NAME: the $preset export failed" >&2
		exit 1
	fi
}

wants() {
	case " $PLATFORMS " in *" $1 "*) return 0 ;; esac
	return 1
}

echo "== $NAME: import"
mkdir -p "$PROJECT/build"
touch "$PROJECT/build/.gdignore"
run_godot 1500 --import >"$WORK/import.log" 2>&1 || true

if wants android; then
	if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
		if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ]; then
			echo "$ANDROID_KEYSTORE_BASE64" | base64 --decode >"$WORK/release.keystore"
			export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$WORK/release.keystore"
			export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${ANDROID_KEYSTORE_USER:?set ANDROID_KEYSTORE_USER}"
			export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${ANDROID_KEYSTORE_PASSWORD:?set ANDROID_KEYSTORE_PASSWORD}"
			echo "   signing with the keystore from ANDROID_KEYSTORE_BASE64"
		else
			export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$ROOT/ci/debug.keystore"
			export GODOT_ANDROID_KEYSTORE_RELEASE_USER="androiddebugkey"
			export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="android"
			echo "   signing with the public debug key ci/debug.keystore"
		fi
	fi
	export_preset "Android" "$OUT/$NAME-android.apk"
	rm -f "$OUT/$NAME-android.apk.idsig"
fi

if wants macos; then
	export_preset "macOS" "$OUT/$NAME-macos.zip"
fi

if wants linux; then
	export_preset "Linux" "$WORK/linux/$NAME.x86_64"
	chmod +x "$WORK/linux/$NAME.x86_64"
	# tar keeps the "executable" flag, which a plain zip download would lose.
	COPYFILE_DISABLE=1 tar -czf "$OUT/$NAME-linux-x86_64.tar.gz" -C "$WORK/linux" "$NAME.x86_64"
fi

if wants web; then
	rm -rf "$OUT/web/$NAME"
	export_preset "Web" "$OUT/web/$NAME/index.html"
	test -s "$OUT/web/$NAME/index.wasm"
fi

echo
(cd "$OUT" && du -sh -- "$NAME"-* web/"$NAME" 2>/dev/null) || true
