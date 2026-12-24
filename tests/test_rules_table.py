#!/usr/bin/env python3
"""The table of rules names only code, tests and pictures that exist."""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "design/verification/rules"

text = (FOLDER / "README.md").read_text()
missing = []
rows = 0
for line in text.splitlines():
    if line.startswith("| ") and line.count("|") == 4 and not line.startswith(("| ---", "| Rule |", "| Before |")):
        rows += 1
        tests = re.findall(r"`(\w+)`", line.split("|")[3])
        if not tests and "by eye" not in line:
            missing.append(f"no test: {line}")
        for name in tests:
            if not any((ROOT / f"tests/test_{name}.{kind}").exists() for kind in ("gd", "py")):
                missing.append(f"tests/test_{name}")
    for path in re.findall(r"`([\w/.]+/[\w.]*|\w+\.cfg)`", line):
        if not any((folder / path).exists() for folder in (ROOT, ROOT / "src")):
            missing.append(path)
for link in re.findall(r"\]\(([^)]+)\)", text):
    if not (FOLDER / link).exists():
        missing.append(link)
if rows < 50:
    missing.append(f"only {rows} rules were read")
for name in missing:
    print("FAIL:", name)
print(f"rules table: {rows} rules, {len(missing)} failure(s)")
sys.exit(1 if missing else 0)
