#!/usr/bin/env bash
# Run every Godot test script under tests/ headlessly.
#
# Usage: scripts/run_godot_tests.sh [path/to/godot]
#   GODOT=/path/to/godot scripts/run_godot_tests.sh
#
# Imports the project first (a fresh checkout has no .godot/ cache, so
# class_name scripts and imported assets cannot load without it), then runs
# each tests/test_*.gd with `--headless --path . --script`. A script fails if
# it exits non-zero, times out (an error before quit() leaves the SceneTree
# running), or prints a script/parse error or failed assertion. The time limit only
# ends a test that hangs, so it is far more than the slowest needs on a busy
# computer; GODOT_TEST_TIMEOUT changes it.
#
# Several tests run at the same time, at most four; GODOT_TEST_JOBS=1 runs them
# one by one. The output still comes in order.
#
# The tests/test_*.py scripts run last. They need only Python, not Godot.
set -uo pipefail

godot="${1:-${GODOT:-godot}}"
timeout_seconds="${GODOT_TEST_TIMEOUT:-180}"
cores="$(nproc 2>/dev/null || echo 1)"
jobs="${GODOT_TEST_JOBS:-$((cores < 4 ? cores : 4))}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if ! command -v "$godot" >/dev/null 2>&1; then
	echo "Godot executable not found: $godot" >&2
	exit 2
fi

echo "Using $("$godot" --version 2>/dev/null | head -n 1) ($godot)"

echo "::group::Import project"
timeout 600 "$godot" --headless --path . --editor --import --quit
import_status=$?
echo "::endgroup::"
if [[ $import_status -ne 0 ]]; then
	echo "Project import failed with exit $import_status" >&2
	exit 1
fi

shopt -s nullglob
tests=(tests/test_*.gd)
if [[ ${#tests[@]} -eq 0 ]]; then
	echo "No Godot test scripts found under tests/test_*.gd" >&2
	exit 1
fi

error_pattern='SCRIPT ERROR|Parse Error|Assertion failed|Failed to load script|Can'"'"'t load script'
log_dir="$(mktemp -d)"
trap 'rm -rf "$log_dir"' EXIT

run_test() {
	timeout "$timeout_seconds" "$godot" --headless --path . --script "res://$1" >"$log_dir/$(basename "$1").log" 2>&1
	echo $? >"$log_dir/$(basename "$1").status"
}

running=0
for test in "${tests[@]}"; do
	if [[ $running -ge $jobs ]]; then
		wait -n
		running=$((running - 1))
	fi
	run_test "$test" &
	running=$((running + 1))
done
wait

passed=0
failed=()
for test in "${tests[@]}"; do
	log="$log_dir/$(basename "$test").log"
	# No status means that the test never ran, which must not pass.
	status="$(cat "$log_dir/$(basename "$test").status" 2>/dev/null || echo 125)"
	echo "::group::$test"
	cat "$log"
	echo "::endgroup::"
	reason=""
	if [[ $status -eq 124 ]]; then
		reason="timed out after ${timeout_seconds}s"
	elif [[ $status -ne 0 ]]; then
		reason="exit $status"
	elif grep -Eq "$error_pattern" "$log"; then
		reason="error in output: $(grep -Em1 "$error_pattern" "$log")"
	fi
	if [[ -z $reason ]]; then
		echo "PASS $test"
		passed=$((passed + 1))
	else
		echo "FAIL $test ($reason)"
		echo "::error file=$test::$test failed: $reason"
		failed+=("$test")
	fi
done

python_tests=(tests/test_*.py)
for test in "${python_tests[@]}"; do
	echo "::group::$test"
	python3 "$test"
	status=$?
	echo "::endgroup::"
	if [[ $status -eq 0 ]]; then
		echo "PASS $test"
		passed=$((passed + 1))
	else
		echo "FAIL $test (exit $status)"
		echo "::error file=$test::$test failed: exit $status"
		failed+=("$test")
	fi
done

echo
echo "Tests: $passed/$((${#tests[@]} + ${#python_tests[@]})) passed"
if [[ ${#failed[@]} -gt 0 ]]; then
	printf 'Failed: %s\n' "${failed[@]}"
	exit 1
fi
