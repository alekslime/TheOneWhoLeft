#!/usr/bin/env bash
# Smoke test: compile every script, load every scene, and fail on any engine error in the log
# (a missing file only prints an ERROR, so the exit code alone would miss it). Then compile every
# level's shaders with a real renderer (needs a display or xvfb-run).
#   GODOT=/path/to/godot tools/check.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG="$(mktemp)"
PARTS="${JOBS:-3}"      # how many processes share the shader check, next to the compile check
trap 'rm -f "$LOG" "$LOG".*' EXIT

"$GODOT" --headless --path . --import >/dev/null 2>&1

# Shaders are only compiled with a real renderer, so open every level once with one (a display, or a
# virtual one through xvfb-run). Skipped, and said so, when neither is there.
RUN=()
if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
	RUN=("$GODOT")
elif command -v xvfb-run >/dev/null; then
	RUN=(xvfb-run -a "$GODOT")
fi
if [ ${#RUN[@]} -gt 0 ]; then
	for i in $(seq "$PARTS"); do
		"${RUN[@]}" --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 320x180 \
			res://tools/shader_check.tscn -- "part=$i/$PARTS" >"$LOG.$i" 2>&1 &
	done
fi
"$GODOT" --headless --path . res://tools/check_project.tscn >"$LOG" 2>&1
status=$?
wait

grep -E '^(checked|OK|FAIL)' "$LOG"
errors="$(grep -E '^(ERROR|SCRIPT ERROR|USER ERROR):' "$LOG" | sort | uniq -c)"
if [ -n "$errors" ]; then
	echo "engine errors:"
	echo "$errors"
	status=1
fi
if [ ${#RUN[@]} -gt 0 ]; then
	for i in $(seq "$PARTS"); do
		grep -E '^shaders:' "$LOG.$i"
		shader_errors="$(grep -A1 -E 'SHADER ERROR' "$LOG.$i" | grep -vE '^--$' | sort | uniq -c)"
		if [ -n "$shader_errors" ] || ! grep -q '^shaders:' "$LOG.$i"; then
			echo "shader errors:"
			echo "${shader_errors:-(the shader check did not finish)}"
			status=1
		fi
	done
else
	echo "shaders: skipped (no display and no xvfb-run)"
fi
[ "$status" -eq 0 ] && echo "check passed" || echo "check FAILED"
exit "$status"
