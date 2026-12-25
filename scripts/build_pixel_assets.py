"""Build Pixelsrc assets and stabilize atlas metadata key order for git.

Also writes assets/gen/creature_points.json: the per-frame attachment point
tracks of every animation of the creatures and the familiar, and the anchor of
every accessory and of its other forms, read from Pixelsrc atlas renders of the
sources. The creatures in assets/creatures/ are drawn by hand and have no such source,
so their points are written down beside their pictures, in points.json.

How creatures move in battle is written by export_battle.py, which this script runs too.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # keep the import below from leaving a cache folder
import export_battle

# The creature point each accessory attaches to.
ACCESSORY_POINTS = {
    "antler_badge": "neck",
    "bowler_hat": "head",
    "brass_bell_collar": "neck",
    "copper_goggles": "head",
    "green_neckerchief": "neck",
    "knitted_scarf": "neck",
    "marigold_wreath": "head",
    "moth_silk_ribbon": "neck",
    "railway_spectacles": "head",
    "straw_boater": "head",
}
# Nobody can befriend it, so it wears nothing and its frames have no points.
WEARS_NOTHING = "antlermoth_guardian_"


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def atlas(*patterns):
    """The atlas metadata of these sources, drawn with the shared palettes."""
    sources = [str(p) for pattern in ("palettes/*.pxl", *patterns) for p in sorted(Path("art/pxl").glob(pattern))]
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(
            ["pxl", "render", *sources, "--format", "atlas", "-o", f"{tmp}/points.png"],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        return json.loads(Path(tmp, "points.json").read_text())


def animation_points(rendered):
    for name, animation in rendered.get("animations", {}).items():
        if name.startswith(WEARS_NOTHING):
            continue
        if "points" not in animation:
            sys.exit(f"animation {name} has no attachment points")
        yield name, animation["points"]


def anchor(frame):
    return {"origin": frame["origin"], "size": [frame["w"], frame["h"]]}


def creature_points():
    rendered = atlas("creatures/*.pxl", "accessories/*.pxl")
    creatures = {}
    for name, points in animation_points(rendered):
        # "mossling_strike_motion" is the state "strike_motion" of the mossling.
        motion = "_motion" if name.endswith("_motion") else ""
        creature, _, state = name.removesuffix(motion).rpartition("_")
        state += motion
        creatures.setdefault(creature, {})[state] = points
    # Neckwear of a hand-drawn creature is shown only within this part of its picture.
    neck_areas = {}
    for path in sorted(Path("assets/creatures").glob("*/points.json")):
        creatures[path.parent.name] = json.loads(path.read_text())
        neck_areas[path.parent.name] = creatures[path.parent.name].pop("neck_area")
    accessories = {}
    for name, point in ACCESSORY_POINTS.items():
        accessories[name] = {"point": point, **anchor(rendered["frames"][name])}
        # How it looks from behind, where that differs.
        if f"{name}_back" in rendered["frames"]:
            accessories[name]["back"] = anchor(rendered["frames"][f"{name}_back"])
        # Cut for one wearer: the sprite "<accessory>_<creature>".
        cuts = {c: anchor(rendered["frames"][f"{name}_{c}"]) for c in creatures if f"{name}_{c}" in rendered["frames"]}
        if cuts:
            accessories[name]["cuts"] = cuts
    # The familiar is no creature. The glow only swaps its palette, so both of
    # its looks share these.
    familiar = dict(animation_points(atlas("characters/familiar.pxl")))
    return {"accessories": accessories, "creatures": creatures, "familiar": familiar, "neck_areas": neck_areas}


if __name__ == "__main__":
    subprocess.run(["pxl", "build", *sys.argv[1:]], check=True)
    export_battle.export()
    write_json(Path("assets/gen/creature_points.json"), creature_points())
    for path in Path("assets/gen").glob("*.json"):
        write_json(path, json.loads(path.read_text()))
