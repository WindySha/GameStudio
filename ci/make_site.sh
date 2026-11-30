#!/bin/bash
# Assembles the GitHub Pages site: the landing page from site/ plus every game's Web export.
#
#   ci/make_site.sh <folder with the Web exports> <output folder>
#
# The first folder holds one folder per game, named <name> (what ci/export.sh leaves in
# dist/web/) or <name>-web (what the workflow downloads). Each game ends up in
# <output>/<name>/, so it is played at https://<user>.github.io/<repository>/<name>/.
set -euo pipefail

if [ $# -ne 2 ]; then
	echo "usage: ci/make_site.sh <folder with the Web exports> <output folder>" >&2
	exit 2
fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WEB="$1"
OUT="$2"

rm -rf "$OUT"
mkdir -p "$OUT/img"
cp -R "$ROOT/site/." "$OUT/"
# The pictures on the landing page are the games' own screenshots.
cp "$ROOT/mario_game/docs/shot_menu.png" "$OUT/img/panda.png"
cp "$ROOT/riddle_castle/docs/shot_title.png" "$OUT/img/riddle.png"
cp "$ROOT/lantern_fox/docs/shot_title.png" "$OUT/img/lantern.png"

count=0
for src in "$WEB"/*/; do
	[ -d "$src" ] || continue
	name="$(basename "$src")"
	name="${name%-web}"
	for f in index.html index.js index.wasm index.pck; do
		if [ ! -s "$src/$f" ]; then
			echo "$src is not a complete Web export: $f is missing" >&2
			exit 1
		fi
	done
	cp -R "$src" "$OUT/$name"
	count=$((count + 1))
done
if [ "$count" -eq 0 ]; then
	echo "no Web exports found in $WEB" >&2
	exit 1
fi

# Every game the landing page links to must be there.
for link in $(grep -oE 'href="[A-Za-z0-9_]+/"' "$OUT/index.html" | cut -d'"' -f2); do
	if [ ! -s "$OUT/${link}index.html" ]; then
		echo "site/index.html links to $link, but there is no such game" >&2
		exit 1
	fi
done

# Serve the files as they are (no Jekyll processing on GitHub Pages).
touch "$OUT/.nojekyll"
du -sh "$OUT"/*/
