#!/bin/bash
# Exports one game for Android, macOS, Linux and Web. Never opens a window.
#
#   ci/export.sh <game folder> [output folder]
#   ci/export.sh riddle_castle dist
#
# Result, in the output folder (default: dist/), <name> being "name" in game.json:
#   <name>-android.apk            install with adb, or open it on the phone
#   <name>-macos.zip              unzip and open the .app
#   <name>-linux-x86_64.tar.gz    unpack and run <name>.x86_64
#   <name>-web.zip                a static site: unpack and serve it with any web server
#
# PLATFORMS="android web" limits the export to some of the four.
# BUILD_NUMBER=12 sets the build number (default: what ci/games.py says).
#
# Export for Android one game at a time on one computer: Godot names its temporary file after
# the current second, so two exports at once spoil each other's package.
#
# Needs Python 3 and Godot 4.7 (GODOT=/path/to/godot, default "godot") with its export
# templates. Android also needs the Android SDK and Java 17 set in Godot's editor settings,
# and the signing key (see ci/signing.sh); on the GitHub runner ci/install_godot.sh and the
# repository secrets take care of all of that.
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
	echo "usage: ci/export.sh <game folder> [output folder]" >&2
	exit 2
fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FOLDER="${1%/}"
PROJECT="$ROOT/$FOLDER"
OUT="${2:-dist}"
GODOT="${GODOT:-godot}"
PLATFORMS="${PLATFORMS:-android macos linux web}"

NAME="$("$ROOT/ci/games.py" get "$FOLDER" name)"
VERSION="$("$ROOT/ci/games.py" get "$FOLDER" version)"
BUILD_NUMBER="${BUILD_NUMBER:-$("$ROOT/ci/games.py" get "$FOLDER" build)}"

mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
PACKAGE="${OUT:?}/${NAME:?}"
WORK="$(mktemp -d)"
SIGNING_TMP=""
PRESETS="$PROJECT/export_presets.cfg"
cp "$PRESETS" "$WORK/export_presets.cfg"
cleanup() {
	cp "$WORK/export_presets.cfg" "$PRESETS"
	rm -rf "${WORK:?}"
	if [ -n "$SIGNING_TMP" ]; then
		rm -rf "${SIGNING_TMP:?}"
	fi
}
trap cleanup EXIT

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
	rm -f "${file:?}"
	if ! run_godot 900 --export-release "$preset" "$file" >"$log" 2>&1 || [ ! -s "$file" ]; then
		rm -f "${file:?}"
		cat "$WORK/import.log" "$log"
		echo "$NAME: the $preset export failed" >&2
		exit 1
	fi
}

wants() {
	case " $PLATFORMS " in *" $1 "*) return 0 ;; esac
	return 1
}

# Every package must carry the certificate in ci/signing_cert.sha256.
check_signature() {
	local apk="$1" sdk="${ANDROID_HOME:-}" tool="" expected actual
	if [ -n "$sdk" ] && [ -d "$sdk/build-tools" ]; then
		tool="$(find -L "$sdk/build-tools" -name apksigner -type f | sort | tail -1)"
	fi
	if [ -z "$tool" ]; then
		if [ -n "${CI:-}" ]; then
			echo "apksigner not found, cannot check the signature" >&2
			exit 1
		fi
		echo "   signature not checked (set ANDROID_HOME to check it)"
		return
	fi
	expected="$(tr -d '[:space:]' <"$ROOT/ci/signing_cert.sha256")"
	"$tool" verify --print-certs "$apk" >"$WORK/certs.txt"
	actual="$(sed -n 's/.*certificate SHA-256 digest: *//p' "$WORK/certs.txt" | sort -u)"
	if [ "$actual" != "$expected" ]; then
		echo "$NAME: signed with the wrong key: $actual, expected $expected" >&2
		rm -f "${apk:?}"
		exit 1
	fi
	echo "   signed with $actual"
}

echo "== $NAME $VERSION (build $BUILD_NUMBER): import"
mkdir -p "$PROJECT/build"
touch "$PROJECT/build/.gdignore"
# Put back by cleanup.
sed "s|^version/code=.*|version/code=$BUILD_NUMBER|" "$WORK/export_presets.cfg" >"$PRESETS"
run_godot 1500 --import >"$WORK/import.log" 2>&1 || true

if wants android; then
	# shellcheck source=ci/signing.sh
	. "$ROOT/ci/signing.sh"
	export_preset "Android" "$PACKAGE-android.apk"
	rm -f "${OUT:?}/${NAME:?}-android.apk.idsig"
	check_signature "$PACKAGE-android.apk"
fi

if wants macos; then
	export_preset "macOS" "$PACKAGE-macos.zip"
fi

if wants linux; then
	export_preset "Linux" "$WORK/linux/$NAME.x86_64"
	chmod +x "$WORK/linux/$NAME.x86_64"
	# tar keeps the "executable" flag, which a plain zip download would lose.
	COPYFILE_DISABLE=1 tar -czf "$PACKAGE-linux-x86_64.tar.gz" -C "$WORK/linux" "$NAME.x86_64"
fi

if wants web; then
	export_preset "Web" "$WORK/web/index.html"
	test -s "$WORK/web/index.wasm"
	# The website reads the version from here.
	printf '{"version": "%s", "build": %s}\n' "$VERSION" "$BUILD_NUMBER" >"$WORK/web/version.json"
	rm -f "${OUT:?}/${NAME:?}-web.zip"
	(cd "$WORK/web" && zip -q -r "$PACKAGE-web.zip" .)
fi

echo
du -sh "$PACKAGE"-* || true
