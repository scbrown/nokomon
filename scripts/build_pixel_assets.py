"""Build Pixelsrc assets and stabilize atlas metadata key order for git.

Also writes assets/gen/creature_points.json: the per-frame attachment point
tracks of every creature animation and the anchor of every accessory and of its
cuts for single creatures, read from a Pixelsrc atlas render of the sources.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

# The creature point each accessory attaches to.
ACCESSORY_POINTS = {
    "bowler_hat": "head",
    "brass_bell_collar": "neck",
    "copper_goggles": "head",
    "green_neckerchief": "neck",
    "knitted_scarf": "neck",
    "straw_boater": "head",
}


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def placing(frame):
    return {"origin": frame["origin"], "size": [frame["w"], frame["h"]]}


def creature_points():
    sources = sorted(str(p) for p in Path("art/pxl/palettes").glob("*.pxl"))
    sources += sorted(str(p) for p in Path("art/pxl/creatures").glob("*.pxl"))
    sources += sorted(str(p) for p in Path("art/pxl/accessories").glob("*.pxl"))
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(
            ["pxl", "render", *sources, "--format", "atlas", "-o", f"{tmp}/points.png"],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        atlas = json.loads(Path(tmp, "points.json").read_text())
    creatures = {}
    for name, animation in atlas.get("animations", {}).items():
        creature, _, state = name.rpartition("_")
        if "points" not in animation:
            sys.exit(f"animation {name} has no attachment points")
        creatures.setdefault(creature, {})[state] = animation["points"]
    accessories = {}
    for name, point in ACCESSORY_POINTS.items():
        accessories[name] = {"point": point, **placing(atlas["frames"][name])}
        # Cut for one wearer: the sprite "<accessory>_<creature>".
        cuts = {c: atlas["frames"][f"{name}_{c}"] for c in creatures if f"{name}_{c}" in atlas["frames"]}
        if cuts:
            accessories[name]["cuts"] = {creature: placing(frame) for creature, frame in cuts.items()}
    return {"accessories": accessories, "creatures": creatures}


subprocess.run(["pxl", "build", *sys.argv[1:]], check=True)
write_json(Path("assets/gen/creature_points.json"), creature_points())
for path in Path("assets/gen").glob("*.json"):
    write_json(path, json.loads(path.read_text()))
