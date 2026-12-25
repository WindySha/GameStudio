#!/bin/bash
# Everything that can be checked without a screen, in one go:
#   1. the self-test: every picture passes the validator (planned differences only, nothing
#      hidden, nothing at the edge, tap zones big enough on every screen shape, colours that
#      colour-blind eyes can tell apart), the rules (either picture, no penalty, bouncing
#      fingers, second fingers, hints), the layouts, saving, and a bot that plays all
#      fifteen pictures to the end
#   2. every screen and every picture opens in Chinese and in English without an error
# Exits with 1 if anything is wrong.
#
#   tools/check.sh            the whole thing (about a minute)
#   GODOT=~/godot/godot tools/check.sh
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
bad=0

# Godot can sit and wait after a parse error when it has no window; never wait for ever.
run() {
	local seconds=$1
	shift
	"$GODOT" --headless --path . "$@" 2>&1 &
	local pid=$!
	( sleep "$seconds"; kill "$pid" 2>/dev/null ) >/dev/null 2>&1 &
	local dog=$!
	wait "$pid"
	local code=$?
	kill "$dog" 2>/dev/null
	return "$code"
}

echo "== self-test: fifteen pictures, the rules, the layouts, saving, the bot"
out=$(run 240 -- --selftest --no-save --quiet)
code=$?
echo "$out" | grep -E "FAILED|^ +!|selftest:|pictures played"
if [ "$code" -ne 0 ] || ! echo "$out" | grep -q "selftest: all good"; then
	bad=1
fi
errors=$(echo "$out" | grep -E "SCRIPT ERROR|^ERROR:|Parse Error" | grep -vE "resources still in use|ObjectDB instances")
if [ -n "$errors" ]; then
	echo "$errors" | head -6 | sed 's/^/      /'
	bad=1
fi

# Opens one screen for a moment and reports any error it prints.
open_screen() {
	local errors
	errors=$(run 60 --quit-after 40 -- "$@" --no-save --quiet \
		| grep -E "SCRIPT ERROR|^ERROR:|Parse Error" | grep -vE "resources still in use|ObjectDB instances")
	if [ -n "$errors" ]; then
		echo "   $* :"
		echo "$errors" | head -4 | sed 's/^/      /'
		bad=1
	fi
}

for lang in zh en; do
	echo "== screens in $lang: title, map, fifteen pictures, hints, celebration"
	open_screen --lang "$lang"
	open_screen --lang "$lang" --screen map
	open_screen --lang "$lang" --screen map --done 15
	for n in $(seq 1 15); do
		open_screen --lang "$lang" --level "$n"
	done
	open_screen --lang "$lang" --level 1 --found 1 --hint --zones
	open_screen --lang "$lang" --level 8 --screen win
	open_screen --lang "$lang" --level 15 --screen win
	open_screen --lang "$lang" --level 6 --safe 120,0,0,60
done

if [ "$bad" -eq 0 ]; then
	echo "all good"
else
	echo "SOMETHING IS WRONG"
fi
exit "$bad"
