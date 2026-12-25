#!/bin/bash
# The self-test of every island (see --selftest in scripts/game.gd), several islands at the
# same time, each in a process of its own. Prints the reports in order; exits with 1 if an
# island fails.
#
#   tools/selftest.sh [first] [last] [switches for the self-test, e.g. --fast --deadends]
#   JOBS=4 tools/selftest.sh          how many at a time (default: the cores less two)
set -uo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-godot}"
cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)
jobs="${JOBS:-$((cores > 3 ? cores - 2 : 1))}"
first=1
last=$(grep -c '"hints": \[' <(sed '/static func showcase/,/^static func count/d' scripts/levels.gd; cat scripts/levels_far.gd))
if [[ "${1:-}" =~ ^[0-9]+$ ]]; then first=$1; last=$1; shift; fi
if [[ "${1:-}" =~ ^[0-9]+$ ]]; then last=$1; shift; fi
export SWITCHES="$*"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export out
seq "$first" "$last" | xargs -P "$jobs" -I{} bash -c '
	"$GODOT" --headless --path . -- --selftest --no-save --level {} $SWITCHES >"$out/{}" 2>&1 || touch "$out/{}.failed"'
bad=0
for n in $(seq "$first" "$last"); do
	grep -vE "^Godot Engine|^$|^selftest: all good|resources still in use|ObjectDB instances" "$out/$n"
	# A crash or a script error says nothing about islands, so look for the good news.
	if [ -e "$out/$n.failed" ] || ! grep -q "selftest: all good" "$out/$n"; then bad=$((bad + 1)); fi
done
echo "islands $first to $last: $([ "$bad" -eq 0 ] && echo "all good" || echo "$bad FAILED")"
[ "$bad" -eq 0 ]
