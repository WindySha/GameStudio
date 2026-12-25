#!/bin/bash
# Everything that can be checked without a screen, in one go:
#   1. every island is solved by the search and played through by the test bot
#   2. every screen and every island opens without a script error
# Several at a time, as many as the computer has cores to spare (see tools/selftest.sh).
# Exits with 1 if anything is wrong.
#
#   tools/check.sh             the whole thing (about a minute)
#   tools/check.sh --fast      skip the search for shortcuts
#   tools/check.sh --deadends  also look for ways to get stuck
set -uo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-godot}"
cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)
jobs="${JOBS:-$((cores > 3 ? cores - 2 : 1))}"
bad=0

echo "== islands: solve, play, three dew drops each"
report=$(tools/selftest.sh "$@") || bad=1
echo "$report" | grep -E "FAILED|^ +!|^islands"
islands=$(echo "$report" | sed -nE 's/^islands 1 to ([0-9]+):.*/\1/p')

# Opens one screen for a moment and prints any error it reports.
open_screen() {
	local errors
	errors=$("$GODOT" --headless --path . --quit-after 50 -- "$@" --no-save 2>&1 \
		| grep -E "SCRIPT ERROR|^ERROR:|Parse Error" | grep -vE "resources still in use|ObjectDB instances")
	if [ -n "$errors" ]; then
		echo "   $* :"
		echo "$errors" | head -4 | sed 's/^/      /'
	fi
}
export -f open_screen

echo "== screens: title, map, ending, $islands islands"
errors=$({
	echo "--fresh"
	echo "--screen map --unlock"
	echo "--screen ending"
	echo "--level 1 --touch"
	for n in $(seq 1 "$islands"); do echo "--level $n"; done
} | xargs -P "$jobs" -I{} bash -c 'open_screen {}')
if [ -n "$errors" ]; then
	echo "$errors"
	bad=1
fi

if [ "$bad" -eq 0 ]; then
	echo "all good"
else
	echo "SOMETHING IS WRONG"
fi
exit "$bad"
