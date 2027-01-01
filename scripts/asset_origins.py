"""Print a sorted JSON inventory of tracked images and fonts in the working tree.

Run python3 scripts/asset_origins.py > origins.json, then use --check origins.json
to compare paths, mappings, export scope and bytes. Stage new files first.
Export scope follows the picture test's shared exclusions and tracked .gdignore
markers. Excluded files remain visible but need no mapping. Unknown exported
origins, ambiguous declarations, missing files and differences exit 1.
"""
import argparse
import ast
from collections import defaultdict
import configparser
from fnmatch import fnmatchcase
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[1]
FONTS = {".fnt", ".ttf", ".otf", ".woff", ".woff2", ".pfont"}


def picture_rules(text):
    """Read only literal declarations, without executing the test module."""
    rules = {}
    for node in ast.parse(text).body:
        if isinstance(node, ast.Assign) and isinstance(node.targets[0], ast.Name):
            name = node.targets[0].id
            if name in {"PICTURES", "MADE_BY_SCRIPTS", "DRAWN_BY_HAND"}:
                if name in rules:
                    raise ValueError(f"duplicate declaration of {name}")
                if isinstance(node.value, ast.Dict):
                    keys = [ast.literal_eval(key) for key in node.value.keys]
                    if len(keys) != len(set(keys)):
                        raise ValueError(f"duplicate key in {name}")
                rules[name] = ast.literal_eval(node.value)
    return rules["PICTURES"], rules["MADE_BY_SCRIPTS"], rules["DRAWN_BY_HAND"]


def exclusions(text):
    presets = configparser.ConfigParser(interpolation=None, default_section="")
    presets.read_string(text)
    filters = []
    for name in presets.sections():
        if not re.fullmatch(r"preset\.[0-9]+", name):
            continue
        if "exclude_filter" not in presets[name]:
            raise ValueError(f"export_presets.cfg [{name}] missing exclude_filter")
        patterns = presets[name]["exclude_filter"].strip('"').split(",")
        filters.append({p.strip() for p in patterns if p.strip()})
    if not filters:
        raise ValueError("no preset exclusion filters")
    return set.intersection(*filters)


def inventory(root):
    paths = set(subprocess.check_output(
        ["git", "ls-files", "-z"], cwd=root
    ).decode("utf-8").split("\0")) - {""}
    errors = []

    def present(path):
        file = root / path
        if path not in paths or file.is_symlink() or not file.is_file():
            errors.append(f"{path}: missing tracked regular file")
            return False
        return True

    def metadata(path):
        if not present(path):
            raise ValueError(errors[-1])
        return (root / path).read_text(encoding="utf-8")

    pictures, scripts, drawings = picture_rules(metadata("tests/test_picture_sources.py"))
    ignored = exclusions(metadata("export_presets.cfg"))
    config = tomllib.loads(metadata("pxl.toml"))
    fonts = metadata("assets/fonts/README.md")
    origins = defaultdict(list)
    source_dir = config["project"].get("src", "unknown")
    for image in config["images"]:
        origins[image["out"]].append({"pxl.toml": image, "src": source_dir})
    for name, atlas in config.get("atlases", {}).items():
        origins[f"{config['project']['out']}/{name}.png"].append({"atlas": atlas, "src": source_dir})
    for path, reason in drawings.items():
        origins[path].append({"drawing": reason})

    # The README describes one release and lists its bitmap descriptors.
    releases = re.findall(r"^(.+? by .+?, from <https?://[^>]+>)", fonts, re.M)
    descriptors = re.findall(r"^\|\s*`([^/`]+\.fnt)`\s*\|", fonts, re.M)
    if len(releases) != 1 or not descriptors:
        errors.append("assets/fonts/README.md: missing or ambiguous font metadata")
    font_pages = {}
    for filename in descriptors:
        path = "assets/fonts/" + filename
        origins[path].extend({"font": release} for release in releases)
        font_pages[path[:-4] + ".png"] = path

    assets = {p for p in paths if Path(p).suffix.lower() in pictures | FONTS}
    for script, pattern in scripts.items():
        matches = [p for p in assets if fnmatchcase(p, pattern)]
        if not matches:
            errors.append(f"{script}: no tracked match for {pattern}")
        if present(script):
            for path in matches:
                origins[path].append({"script": script, "pattern": pattern})
    for path in (origins.keys() | font_pages.keys()) - assets:
        errors.append(f"{path}: missing declared asset")

    rows = []
    for path in sorted(assets):
        exported = not any(
            d.name.startswith(".") or (d / ".gdignore").as_posix() in paths
            for d in Path(path).parents
        ) and not any(fnmatchcase(path, pattern) for pattern in ignored)
        candidates = origins[path]
        if len(candidates) == 1:
            source = candidates[0]
        elif candidates:
            source = {"ambiguous": candidates}
            errors.append(f"{path}: ambiguous source")
        else:
            source = "unknown"
            if exported:
                errors.append(f"{path}: unknown source")
        digest = hashlib.sha256((root / path).read_bytes()).hexdigest() if present(path) else "unknown"
        row = dict(path=path, source=source, sha256=digest, exported=exported)
        if path in font_pages:
            row["descriptor"] = font_pages[path]
        rows.append(row)
    return rows, sorted(errors)


def differences(previous, current):
    if not isinstance(previous, list) or not all(
        isinstance(row, dict) and isinstance(row.get("path"), str) for row in previous
    ):
        raise ValueError("expected a JSON array of inventory rows")
    old = {row["path"]: row for row in previous}
    if len(old) != len(previous):
        raise ValueError("duplicate path in reference inventory")
    for row in current:
        path = row["path"]
        if path not in old:
            yield f"{path}: added"
            continue
        before = old.pop(path)
        for field in sorted(before.keys() | row.keys()):
            if field not in before or field not in row or before[field] != row[field]:
                yield f"{path}: changed {field}"
    for path in sorted(old):
        yield f"{path}: removed"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", type=Path, help="compare with a previous JSON inventory")
    args = parser.parse_args()
    try:
        rows, errors = inventory(ROOT)
        if args.check:
            errors.extend(differences(json.loads(args.check.read_text(encoding="utf-8")), rows))
    except (OSError, ValueError, KeyError, TypeError, SyntaxError, configparser.Error,
            subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
    print(json.dumps(rows, indent=2, sort_keys=True))
    for error in errors:
        print(error, file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
