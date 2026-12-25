#!/bin/bash
# Sets up a Linux CI runner for ci/export.sh:
#   - downloads Godot and the export templates this repository uses (checksums verified),
#     into $GODOT_DIR (default ~/godot) so the folder can be cached between runs;
#   - writes Godot's editor settings: where the Android SDK and Java are.
#
# The Godot version is the one in ci/godot_version.
#
# Expects ANDROID_HOME and JAVA_HOME (Java 17) to be set, as they are on GitHub's runners
# after actions/setup-java.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' <"$ROOT/ci/godot_version")"
DIR="${GODOT_DIR:-$HOME/godot}"
URL="https://github.com/godotengine/godot/releases/download/$VERSION"
# Only the templates for Android, Linux x86_64, macOS and Web without threads.
TEMPLATES="android_debug.apk android_release.apk linux_debug.x86_64 linux_release.x86_64
	macos.zip web_nothreads_debug.zip web_nothreads_release.zip icudt_godot.dat version.txt"

if [ ! -x "$DIR/godot" ] || [ ! -f "$DIR/templates/version.txt" ]; then
	echo "Downloading Godot $VERSION"
	rm -rf "$DIR"
	mkdir -p "$DIR/templates"
	tmp="$(mktemp -d)"
	editor="Godot_v${VERSION}_linux.x86_64.zip"
	tpz="Godot_v${VERSION}_export_templates.tpz"
	(
		cd "$tmp"
		curl -fsSL --retry 3 -O "$URL/SHA512-SUMS.txt" -O "$URL/$editor" -O "$URL/$tpz"
		grep -E "  ($editor|$tpz)\$" SHA512-SUMS.txt >sums.txt
		[ "$(wc -l <sums.txt)" -eq 2 ]
		sha512sum -c sums.txt
		unzip -q "$editor"
		mv "Godot_v${VERSION}_linux.x86_64" "$DIR/godot"
		chmod +x "$DIR/godot"
		for f in $TEMPLATES; do
			unzip -q -j "$tpz" "templates/$f" -d "$DIR/templates"
		done
	)
	rm -rf "$tmp"
else
	echo "Using cached Godot in $DIR"
fi

# Godot looks for templates in a folder named after its version, e.g. 4.7.2.stable.
data="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates"
mkdir -p "$data"
ln -sfn "$DIR/templates" "$data/$(cat "$DIR/templates/version.txt")"

# Godot refuses to export for Android unless some debug key exists. This one is made up on
# the spot and signs nothing: the packages are signed with the key from ci/signing.sh.
unused_key="$(mktemp -d)/unused.keystore"
"${JAVA_HOME:?JAVA_HOME is not set}/bin/keytool" -genkeypair -keystore "$unused_key" \
	-storepass android -keypass android -alias androiddebugkey -dname "CN=unused" \
	-keyalg RSA -validity 30

# Editor settings are per minor version: editor_settings-4.7.tres.
config="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
minor="$(echo "${VERSION%%-*}" | cut -d. -f1,2)"
mkdir -p "$config"
cat >"$config/editor_settings-$minor.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "${ANDROID_HOME:?ANDROID_HOME is not set}"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$unused_key"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

if [ -n "${GITHUB_PATH:-}" ]; then
	echo "$DIR" >>"$GITHUB_PATH"
fi
"$DIR/godot" --version
