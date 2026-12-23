#!/usr/bin/env bash
# Behaviour tests: plays the game with real physics and a real renderer, and fails if any test does.
# Needs a display, or xvfb-run. Run tools/check.sh first (it also imports the project).
#   GODOT=/path/to/godot tools/tests.sh [story_test death_test ...]
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
TIMEOUT="${TEST_TIMEOUT:-900}"   # seconds per test
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=(house_test death_test body_test space_test story_test)

RUN=("$GODOT")
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
	command -v xvfb-run >/dev/null || { echo "tests: need a display or xvfb-run"; exit 1; }
	RUN=(xvfb-run -a "$GODOT")
fi
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

failed=()
for t in "${TESTS[@]}"; do
	echo "== $t"
	start=$SECONDS
	timeout "$TIMEOUT" "${RUN[@]}" --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 \
		"res://tools/$t.tscn" -- "out=$OUT/$t" >"$OUT/$t.log" 2>&1
	code=$?
	grep -E '(PASS|FAIL|RESULT|SCRIPT ERROR)' "$OUT/$t.log" | head -200
	if [ $code -eq 0 ]; then
		echo "-- $t passed ($((SECONDS - start)) s)"
	else
		[ $code -eq 124 ] && echo "-- $t timed out after ${TIMEOUT} s" || echo "-- $t FAILED (exit $code)"
		tail -30 "$OUT/$t.log"
		failed+=("$t")
	fi
done
if [ ${#failed[@]} -gt 0 ]; then
	echo "tests FAILED: ${failed[*]}"
	exit 1
fi
echo "tests passed"
