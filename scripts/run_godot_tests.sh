#!/usr/bin/env bash
# Run every Godot test script under tests/ headlessly.
#
# Usage: scripts/run_godot_tests.sh [--part K/N] [path/to/godot]
#   GODOT=/path/to/godot scripts/run_godot_tests.sh
#
# --part 2/8 runs only the second of eight parts; scripts/test_parts.py divides
# the files by the seconds they took on CI, and all parts together are every
# test file once. Without it every file runs; --part without a value is an error.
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
# Each file says how many seconds it took; the slowest ten stand at the end.
set -uo pipefail

part=""
if [[ ${1:-} == --part ]]; then
	part="${2:-}"
	# An empty part would run every file and hide a broken division.
	if [[ -z $part || $part == -* ]]; then
		echo "--part needs a part written like 2/8, the second of eight." >&2
		exit 2
	fi
	shift 2
fi
godot="${1:-${GODOT:-godot}}"
timeout_seconds="${GODOT_TEST_TIMEOUT:-180}"
cores="$(nproc 2>/dev/null || echo 1)"
jobs="${GODOT_TEST_JOBS:-$((cores < 4 ? cores : 4))}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

shopt -s nullglob
if [[ -n $part ]]; then
	if ! listed="$(python3 scripts/test_parts.py part "$part")"; then
		exit 2
	fi
	tests=()
	python_tests=()
	while IFS= read -r file; do
		case "$file" in
		*.gd) tests+=("$file") ;;
		*.py) python_tests+=("$file") ;;
		esac
	done <<<"$listed"
	echo "Part $part: ${#tests[@]} Godot and ${#python_tests[@]} Python test files"
else
	tests=(tests/test_*.gd)
	python_tests=(tests/test_*.py)
	if [[ ${#tests[@]} -eq 0 ]]; then
		echo "No Godot test scripts found under tests/test_*.gd" >&2
		exit 1
	fi
fi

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

error_pattern='SCRIPT ERROR|Parse Error|Assertion failed|Failed to load script|Can'"'"'t load script'
log_dir="$(mktemp -d)"
trap 'rm -rf "$log_dir"' EXIT

now() {
	echo "${EPOCHREALTIME/,/.}"
}

seconds_since() {
	awk -v start="$1" -v end="$(now)" 'BEGIN { printf "%.1f", end - start }'
}

run_test() {
	local start
	start="$(now)"
	timeout "$timeout_seconds" "$godot" --headless --path . --script "res://$1" >"$log_dir/$(basename "$1").log" 2>&1
	echo $? >"$log_dir/$(basename "$1").status"
	seconds_since "$start" >"$log_dir/$(basename "$1").seconds"
}

times=()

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
	took="$(cat "$log_dir/$(basename "$test").seconds" 2>/dev/null || echo 0.0)"
	times+=("$took $test")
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
		echo "PASS $test (${took}s)"
		passed=$((passed + 1))
	else
		echo "FAIL $test (${took}s) ($reason)"
		echo "::error file=$test::$test failed: $reason"
		failed+=("$test")
	fi
done

for test in "${python_tests[@]}"; do
	echo "::group::$test"
	start="$(now)"
	python3 "$test"
	status=$?
	took="$(seconds_since "$start")"
	times+=("$took $test")
	echo "::endgroup::"
	if [[ $status -eq 0 ]]; then
		echo "PASS $test (${took}s)"
		passed=$((passed + 1))
	else
		echo "FAIL $test (${took}s) (exit $status)"
		echo "::error file=$test::$test failed: exit $status"
		failed+=("$test")
	fi
done

echo
echo "Slowest ten:"
if [[ ${#times[@]} -gt 0 ]]; then
	printf '%s\n' "${times[@]}" | sort -rn | head -n 10 | awk '{ printf "  %7ss %s\n", $1, $2 }'
fi
echo "Tests: $passed/$((${#tests[@]} + ${#python_tests[@]})) passed"
if [[ ${#failed[@]} -gt 0 ]]; then
	printf 'Failed: %s\n' "${failed[@]}"
	exit 1
fi
