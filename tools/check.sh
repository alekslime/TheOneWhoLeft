#!/usr/bin/env bash
# Smoke test: compile every script, load every scene, and fail on any engine error in the log
# (a missing file only prints an ERROR, so the exit code alone would miss it).
#   GODOT=/path/to/godot tools/check.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . res://tools/check_project.tscn >"$LOG" 2>&1
status=$?

grep -E '^(checked|OK|FAIL)' "$LOG"
errors="$(grep -E '^(ERROR|SCRIPT ERROR|USER ERROR):' "$LOG" | sort | uniq -c)"
if [ -n "$errors" ]; then
	echo "engine errors:"
	echo "$errors"
	status=1
fi
[ "$status" -eq 0 ] && echo "check passed" || echo "check FAILED"
exit "$status"
