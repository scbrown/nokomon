#!/usr/bin/env python3
"""Say in a few lines how a play of the story went, and pick a handful of its pictures.

Usage: tests/play/summary.py REPORT_FOLDER BUILD PICTURES_FOLDER

Reads REPORT_FOLDER/report.json of tests/play/play_story.py and prints Markdown: the
steps done of all steps, the time, and the first step that failed, with the name of its
picture. Copies the pictures that show the lines of the vision, and the last ones of each
failed step, into PICTURES_FOLDER. Exits with 1 if the report has no run of BUILD.
"""

import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from play_story import SHOWN  # noqa: E402

# The pictures of the vision, and at most so many more of each step that failed.
FAILED_PICTURES = 3


def summary(run, report_folder, pictures_folder):
    steps = run["steps"]
    done = sum(step["result"] == "done" for step in steps)
    skipped = sum(step["result"] == "skipped" for step in steps)
    failed = [step for step in steps if step["result"] == "failed"]
    good = bool(steps) and not failed and not run["problems"]
    out = [
        "## %s: %s" % (run["name"], "passed" if good else "failed"),
        "",
        "| Steps done | Skipped | Failed | Battles | Time of play | Time it took |",
        "| --- | --- | --- | --- | --- | --- |",
        "| %d of %d | %d | %d | %d | %.0f minutes | %.1f minutes |" % (
            done, len(steps), skipped, len(failed), len(run["battles"]), run["seconds"] / 60, run["real_seconds"] / 60),
        "",
    ]
    wanted = [name for names in SHOWN.values() for name in names]
    for number, step in enumerate(failed):
        pictures = list(dict.fromkeys(run["pictures"].get(step["step"], [])))[-FAILED_PICTURES:]
        wanted += pictures
        note = " ".join((step["note"] or "no note").split())
        if number == 0:
            out += ["**First step that failed:** %s (`%s`): %s" % (step["title"], step["step"], note), "",
                    "Its picture: " + (", ".join(f"`{name}.png`" for name in pictures) if pictures else "none was taken"), ""]
        else:
            out.append("- Also failed: %s (`%s`): %s" % (step["title"], step["step"], note))
    if len(failed) > 1:
        out.append("")
    if run["problems"]:
        out.append("**Engine errors and warnings, or trouble in the play:** %d. The first:" % len(run["problems"]))
        out += ["", "```", run["problems"][0][:1000], "```", ""]
    pictures_folder.mkdir(parents=True, exist_ok=True)
    for name in dict.fromkeys(wanted):
        picture = report_folder / run["name"] / (name + ".png")
        if picture.is_file():
            shutil.copy(picture, pictures_folder / picture.name)
    return "\n".join(out)


def main():
    report_folder, build, pictures_folder = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    try:
        runs = json.loads((report_folder / "report.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        runs = []
    run = next((run for run in runs if run["name"] == build), None)
    if run is None:
        print(f"## {build}: failed\n\nThe play wrote no report. The log says why.")
        return 1
    print(summary(run, report_folder, pictures_folder))
    return 0


if __name__ == "__main__":
    sys.exit(main())
