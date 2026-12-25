#!/bin/bash
# Everything that can be checked without a screen, in one go:
#   1. the rules: shots, snapping, matches, drops, sending and warning, every level
#      cleared by a bot, computer against computer for each friend, saving
#   2. the screens: laid out at eight phone, foldable and tablet sizes; fingers, the
#      back button, pausing; a level and a battle folded and unfolded in mid-play
#   3. every screen, every level and every friend opened in both languages without
#      a script error
# Exits with 1 if anything is wrong.
#
#   tools/check.sh          the whole thing (about five minutes)
#   tools/check.sh --fast   fewer shots and battles in step 1 (about two minutes)
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
command -v "$GODOT" >/dev/null 2>&1 || GODOT="$HOME/godot/godot"
bad=0
LOG=$(mktemp -t bubble_whale_check)
trap 'rm -f "$LOG"' EXIT

# Runs Godot without a window for at most $1 seconds, output into $LOG. Godot can wait
# for ever after a script that does not parse, so that is watched for too.
run() {
	local limit=$1
	shift
	: >"$LOG"
	"$GODOT" --headless --path . "$@" >"$LOG" 2>&1 &
	local pid=$! start=$SECONDS
	while kill -0 "$pid" 2>/dev/null; do
		sleep 0.2
		if grep -qE "Parse Error|Failed to load script" "$LOG"; then
			sleep 0.3
			kill -9 "$pid" 2>/dev/null
			echo "   stopped: a script does not parse" >>"$LOG"
			break
		fi
		if [ $((SECONDS - start)) -ge "$limit" ]; then
			kill -9 "$pid" 2>/dev/null
			echo "ERROR: still running after $limit s, stopped" >>"$LOG"
			break
		fi
	done
	wait "$pid" 2>/dev/null
}

# What Godot printed that should not be there (it always complains a little on exit).
errors() {
	grep -E "SCRIPT ERROR|^ERROR:|Parse Error|Failed to load script" "$LOG" \
		| grep -vE "resources still in use|ObjectDB instances"
}

echo "== rules: shots, matches, sending, levels, computer against computer"
run 900 -- --selftest --no-save ${1:-}
grep -E "^ok|FAILED|^ +!|selftest:" "$LOG"
grep -q "^selftest: all good" "$LOG" || bad=1
[ -z "$(errors)" ] || { errors | head -5 | sed 's/^/   /'; bad=1; }

echo "== screens: eight sizes, fingers, pausing, folding in mid-play"
run 600 --fixed-fps 60 -- --resizetest --no-save
grep -E "^ok|FAILED|^ +!|resizetest:" "$LOG"
grep -q "^resizetest: all good" "$LOG" || bad=1
[ -z "$(errors)" ] || { errors | head -5 | sed 's/^/   /'; bad=1; }

# Opens one screen for a moment and reports any error it prints.
open_screen() {
	run 90 --quit-after "${frames:-60}" -- "$@" --no-save
	local found
	found=$(errors)
	if [ -n "$found" ]; then
		echo "   $* :"
		echo "$found" | head -4 | sed 's/^/      /'
		bad=1
	fi
	opened=$((opened + 1))
}

echo "== every screen, 18 levels and 3 friends, in Chinese and in English"
opened=0
for lang in zh en; do
	open_screen --lang $lang
	open_screen --lang $lang --screen modes
	open_screen --lang $lang --screen map
	open_screen --lang $lang --screen map --unlock
	open_screen --lang $lang --screen friends
	open_screen --lang $lang --screen levelwin --at 3
	open_screen --lang $lang --screen win --at 2
	open_screen --lang $lang --screen again --at 1
	open_screen --lang $lang --screen pause
	for n in $(seq 1 18); do
		open_screen --lang $lang --level "$n"
	done
	for n in 1 2 3; do
		open_screen --lang $lang --battle "$n"
	done
	# The first-time hints, the aim line off a wall, bubbles on their way, and the
	# game playing itself at ten times the speed.
	open_screen --lang $lang --level 1 --tutorial
	open_screen --lang $lang --level 4 --tutorial
	open_screen --lang $lang --level 9 --aim -52
	open_screen --lang $lang --battle 2 --incoming 6
	frames=1500 open_screen --lang $lang --level 12 --demo --speed 10
	frames=1500 open_screen --lang $lang --battle 3 --demo --speed 10
done
echo "   $opened opened"

if [ "$bad" -eq 0 ]; then
	echo "all good"
else
	echo "SOMETHING IS WRONG"
fi
exit "$bad"
