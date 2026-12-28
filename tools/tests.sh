#!/usr/bin/env bash
# Behaviour tests: plays the game with real physics and a real renderer, and fails if any test does.
# Needs a display, or xvfb-run. Run tools/check.sh first (it also imports the project).
#   GODOT=/path/to/godot tools/tests.sh [story_test death_test ...]   (story_test:mansion for one level)
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
TIMEOUT="${TEST_TIMEOUT:-600}"   # seconds per test (per level for story_test)
TESTS=("$@")
[ ${#TESTS[@]} -eq 0 ] && TESTS=(house_test death_test save_test body_test space_test combat_test story_test)

RUN=("$GODOT")
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
	command -v xvfb-run >/dev/null || { echo "tests: need a display or xvfb-run"; exit 1; }
	RUN=(xvfb-run -a "$GODOT")
fi
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

# story_test runs one level per process: each starts clean, and a failure names its level. The two
# longest go in parts (PARTS in story_test.gd), so none runs into the time limit on a slow machine.
STORY_LEVELS=(cellar hooks corridor rooms lights_out.{1,2,3,4} abattoir mansion breach blind_spot other_house.{1,2} stairway plaza)
RUNS=()
for t in "${TESTS[@]}"; do
	if [ "$t" = story_test ]; then
		for l in "${STORY_LEVELS[@]}"; do RUNS+=("story_test:$l"); done
	else
		RUNS+=("$t")
	fi
done

failed=()
for t in "${RUNS[@]}"; do
	echo "== $t"
	scene="${t%%:*}"
	args=("out=$OUT/$scene")
	[ "$t" != "$scene" ] && args+=("${t#*:}")
	log="$OUT/${t/:/-}.log"
	start=$SECONDS
	timeout "$TIMEOUT" "${RUN[@]}" --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 \
		"res://tools/$scene.tscn" -- "${args[@]}" >"$log" 2>&1
	code=$?
	grep -E '(PASS|FAIL|RESULT|SCRIPT ERROR)' "$log" | head -200
	if [ $code -eq 0 ]; then
		echo "-- $t passed ($((SECONDS - start)) s)"
	else
		[ $code -eq 124 ] && echo "-- $t timed out after ${TIMEOUT} s" || echo "-- $t FAILED (exit $code)"
		tail -30 "$log"
		failed+=("$t")
	fi
done
if [ ${#failed[@]} -gt 0 ]; then
	echo "tests FAILED: ${failed[*]}"
	exit 1
fi
echo "tests passed"
