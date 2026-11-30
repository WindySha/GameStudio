#!/bin/bash
# Everything that can be checked without a screen, in one go:
#   1. every island is solved by the search and played through by the test bot
#   2. every screen and every island opens without a script error
# Exits with 1 if anything is wrong.
#
#   tools/check.sh          the whole thing (about two minutes)
#   tools/check.sh --fast   skip the search for shortcuts
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
bad=0

echo "== islands: solve, play, three dew drops each"
"$GODOT" --headless --path . -- --selftest --no-save ${1:-} 2>&1 | grep -E "FAILED|^ +!|selftest:"
[ "${PIPESTATUS[0]}" -eq 0 ] || bad=1

# Opens one screen for a moment and reports any error it prints.
open_screen() {
	local errors
	errors=$("$GODOT" --headless --path . --quit-after 50 -- "$@" --no-save 2>&1 \
		| grep -E "SCRIPT ERROR|^ERROR:|Parse Error" | grep -vE "resources still in use|ObjectDB instances")
	if [ -n "$errors" ]; then
		echo "   $* :"
		echo "$errors" | head -4 | sed 's/^/      /'
		bad=1
	fi
}

echo "== screens: title, map, ending, twenty islands"
open_screen
open_screen --screen map --unlock
open_screen --screen ending
for n in $(seq 1 20); do
	open_screen --level "$n"
done
open_screen --level 1 --touch

if [ "$bad" -eq 0 ]; then
	echo "all good"
else
	echo "SOMETHING IS WRONG"
fi
exit "$bad"
