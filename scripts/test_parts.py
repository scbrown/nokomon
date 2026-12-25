#!/usr/bin/env python3
"""Divide the test files into parts that take about the same time.

    scripts/test_parts.py part 2/8        the files of part 2 of 8, one per line
    scripts/test_parts.py list            every test file
    scripts/test_parts.py record LOG...   write tests/durations.txt from test logs

tests/durations.txt holds the seconds each file took on CI, the average of the
logs it was recorded from. A Godot test runs beside three others, so it costs a
quarter of its time; a Python test runs alone. The files go from the longest to
the shortest, each into the part that has the least so far, and a part lists
its longest file first, so that it also starts first. A file that is not in tests/durations.txt yet costs as much as the
average file of its kind, so a new test finds a part by itself; record the times
again now and then to keep the parts even.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
DURATIONS = ROOT / "tests/durations.txt"
# How many Godot tests run at the same time in one part (GODOT_TEST_JOBS on CI).
GODOT_JOBS = 4
RESULT = re.compile(r"(?:PASS|FAIL) (tests/test_\S+\.(?:gd|py)) \((\d+(?:\.\d+)?)s\)")


def test_files(root=ROOT):
    tests = root / "tests"
    return sorted(f"tests/{p.name}" for pattern in ("test_*.gd", "test_*.py") for p in tests.glob(pattern))


def read_durations(path=DURATIONS):
    durations = {}
    if path.exists():
        for line in path.read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                seconds, name = line.split(None, 1)
                durations[name.strip()] = float(seconds)
    return durations


def cost(name, seconds):
    return seconds / GODOT_JOBS if name.endswith(".gd") else seconds


def weights(files, durations):
    """What each file costs its part; a file without a time costs the average of its kind."""
    average = {}
    for kind in (".gd", ".py"):
        known = [s for n, s in durations.items() if n.endswith(kind)]
        average[kind] = sum(known) / len(known) if known else 10.0
    return {name: cost(name, durations.get(name, average[Path(name).suffix])) for name in files}


def parts(files, durations, count):
    """Split files into count lists; every file is in exactly one of them."""
    if count < 1:
        raise ValueError("there must be at least one part")
    weighted = [(weight, name) for name, weight in weights(files, durations).items()]
    weighted.sort(key=lambda item: (-item[0], item[1]))
    loads = [0.0] * count
    result = [[] for _ in range(count)]
    for weight, name in weighted:
        least = min(range(count), key=lambda i: (loads[i], i))
        loads[least] += weight
        result[least].append(name)
    return result


def parse_part(text):
    match = re.fullmatch(r"(\d+)/(\d+)", text)
    if not match:
        raise ValueError(f"a part is written like 2/6, not {text!r}")
    index, count = int(match[1]), int(match[2])
    if not 1 <= index <= count:
        raise ValueError(f"part {index} of {count} does not exist")
    return index, count


def record(logs, path=DURATIONS):
    seen = {}
    for log in logs:
        for line in Path(log).read_text(errors="replace").splitlines():
            match = RESULT.search(line)
            if match:
                seen.setdefault(match[1], []).append(float(match[2]))
    durations = {name: sum(times) / len(times) for name, times in seen.items()}
    lines = ["# Seconds each test file took on CI; scripts/test_parts.py record writes it."]
    lines += [f"{durations[name]:.1f} {name}" for name in sorted(durations)]
    path.write_text("\n".join(lines) + "\n")
    return len(durations)


def main(argv):
    if len(argv) == 2 and argv[0] == "part":
        index, count = parse_part(argv[1])
        print("\n".join(parts(test_files(), read_durations(), count)[index - 1]))
    elif argv == ["list"]:
        print("\n".join(test_files()))
    elif len(argv) >= 2 and argv[0] == "record":
        print(f"{record(argv[1:])} durations written to {DURATIONS.relative_to(ROOT)}")
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except ValueError as error:
        print(error, file=sys.stderr)
        sys.exit(2)
