#!/usr/bin/env python3
"""One more animation or frame never changes what is there already.

The exporters keep each frame of a sheet where it is and put new ones at the end, in the
order written beside the sheet (scripts/sheet_order.py); everything else asks for animations
by name. The drill grows each sheet that can grow with three animations, one whose name
comes first in the alphabet, one in the middle and one last, and every animation that was
there must show the same pixels in the same order at the same speed.

Without Pixelsrc the drill goes as far as the exporters' lists, the SpriteFrames and the
pack messages made of them. With it the sheets are drawn too, with the marks of the
familiar, the attachment points and a live drawing. The pixelsrc check on CI sets
NOKOMON_PXL_DRILL=1, so that there a missing Pixelsrc is a failure and not a skip.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tools/live")]
import export_battle  # noqa: E402
import export_familiar  # noqa: E402
import export_player  # noqa: E402
import packing  # noqa: E402
import sheet_order  # noqa: E402
import sprite_frames  # noqa: E402

GEN = ROOT / "assets/gen"
PXL = shutil.which("pxl")
NEEDS_PXL = os.environ.get("NOKOMON_PXL_DRILL") == "1"
# First in the alphabet, in the middle, and last.
NEW = ("aaa_drill", "mmm_drill", "zzz_drill")


def creatures():
    """The creatures whose battle sheet the exporter makes."""
    return [path.name.removesuffix("_poses.pxl") for path in sorted((ROOT / "art/pxl/creatures").glob("*_poses.pxl"))
            if export_battle.animations(path.name.removesuffix("_poses.pxl"), path.read_text())]


def sheets():
    """Each sheet that can grow: its key, its source in art/pxl, its order and its SpriteFrames, all from the root."""
    yield "familiar", "characters/familiar.pxl", "familiar/familiar"
    yield "player", "characters/player.pxl", "player/player"
    for creature in creatures():
        yield creature, f"creatures/{creature}_poses.pxl", f"battle_motion/{creature}"


def grown_objects(text, size=None):
    """A JSON source with three more sprites and animations. Each new animation also shows a frame that
    was there, so that a frame which is asked for again cannot move either."""
    content = list(export_player.objects(text))
    sprite = next(o for o in content if o["type"] == "sprite" and (size is None or o["size"] == size))
    old = sorted((o for o in content if o["type"] == "animation"), key=lambda o: o["name"])[-1]["frames"][0]
    more = []
    for name in NEW:
        more.append(dict(sprite, name=f"{name}_frame"))
        more.append({"type": "animation", "name": name, "frames": [f"{name}_frame", old], "duration": 90, "loop": True})
    # Where they stand in the file does not count here: these exporters take the names, not the places in the file.
    return text.rstrip() + "\n\n" + "\n".join(json.dumps(o) for o in more) + "\n"


def grown_poses(creature, text):
    """A poses source with three more motions: the first before all others, one in the middle, one at the end."""
    found = list(export_battle.ANIMATION.finditer(text))
    width, height = re.search(r"type: ?'sprite'.*?size: ?\[(\d+),\s*(\d+)\]", text, re.DOTALL).groups()
    first = re.search(r"type: ?'sprite',\s*name: ?'(\w+)'", text)[1]
    palette = re.search(r"palette: ?'(\w+)'", text)[1]
    old = re.findall(r"'(\w+)'", found[-1][2])[-1]

    def motion(name):
        return (f"{{type:'sprite',name:'{creature}_{name}_frame',size:[{width},{height}],palette:'{palette}',extends:'{first}'}}\n"
                f"{{type:'animation',name:'{creature}_{name}_motion',frames:['{creature}_{name}_frame','{old}'],"
                f"frame_durations:[90,90],loop:false}}\n")
    middle = found[len(found) // 2].start()
    return (text[:found[0].start()] + motion(NEW[0]) + text[found[0].start():middle] + motion(NEW[1]) + text[middle:]
            + "\n" + motion(NEW[2]))


def grown(key, source, text):
    if source.startswith("creatures/"):
        return grown_poses(key, text)
    return grown_objects(text, [export_familiar.SIZE] * 2 if key == "familiar" else None)


def frames_text(key, source, text, order):
    """The SpriteFrames that the exporter writes for this source, with this order file."""
    if key == "familiar":
        return export_familiar.sprite_frames(*export_familiar.sheet(list(export_player.objects(text)), order))
    if key == "player":
        return export_player.sprite_frames(*export_player.sheet(list(export_player.objects(text)), order))
    names, size, motions = export_battle.sheet(key, text, order)
    return export_battle.sprite_frames(key, names, size, motions)


class Places(unittest.TestCase):
    """What is there keeps its place."""

    def test_each_sheet_has_its_order_and_follows_it(self):
        """The order lies beside the sheet, and the committed SpriteFrames are what it makes."""
        for key, source, sheet in sheets():
            with self.subTest(sheet=sheet), tempfile.TemporaryDirectory() as work:
                order = GEN / f"{sheet}_order.txt"
                self.assertTrue(order.exists(), f"{order.relative_to(ROOT)} is missing: restore it from version control")
                copy = Path(work) / order.name
                shutil.copy(order, copy)
                text = (ROOT / "art/pxl" / source).read_text()
                self.assertEqual(frames_text(key, source, text, copy), (GEN / f"{sheet}_frames.tres").read_text())
                self.assertEqual(copy.read_text(), order.read_text(), "the order is current: nothing new to add")

    def test_existing_sheet_requires_its_order(self):
        with tempfile.TemporaryDirectory() as work:
            order = Path(work) / "x_order.txt"
            (Path(work) / "x.png").touch()
            with self.assertRaisesRegex(SystemExit, r"x_order\.txt.*missing.*restore.*version control"):
                sheet_order.places(order, ["b", "a"], "x.png")
            self.assertFalse(order.exists())

    def test_duplicate_frame_reports_its_line_before_appending(self):
        with tempfile.TemporaryDirectory() as work:
            order = Path(work) / "x_order.txt"
            original = "# frames\na\n\n- b\n  a  \n"
            order.write_text(original)
            with self.assertRaisesRegex(SystemExit, r"x_order\.txt:5: duplicate frame 'a'"):
                sheet_order.places(order, ["a", "c"], "x.png")
            self.assertEqual(order.read_text(), original)

    def test_new_frames_go_to_the_end(self):
        with tempfile.TemporaryDirectory() as work:
            order = Path(work) / "x_order.txt"
            self.assertEqual(sheet_order.places(order, ["b", "c"], "x.png"), ["b", "c"])
            self.assertEqual(sheet_order.places(order, ["a", "b", "bb", "c"], "x.png"), ["b", "c", "a", "bb"])
            self.assertEqual(sheet_order.read(order), ["b", "c", "a", "bb"])

    def test_taking_a_frame_out_says_so_and_moves_nothing(self):
        with tempfile.TemporaryDirectory() as work:
            order = Path(work) / "x_order.txt"
            sheet_order.places(order, ["a", "b", "c"], "x.png")
            with self.assertRaisesRegex(SystemExit, r"x_order.txt has a place for b, which x.png no longer draws.*'- b'"):
                sheet_order.places(order, ["a", "c"], "x.png")
            order.write_text(order.read_text().replace("\nb\n", "\n- b\n"))
            self.assertEqual(sheet_order.places(order, ["a", "c", "d"], "x.png"), ["a", None, "c", "d"])

    def test_a_frame_taken_out_leaves_its_place_empty_in_the_sheet(self):
        with tempfile.TemporaryDirectory() as work:
            order = Path(work) / "familiar_order.txt"
            order.write_text((GEN / "familiar/familiar_order.txt").read_text())
            content = list(export_player.objects((ROOT / "art/pxl/characters/familiar.pxl").read_text()))
            before = sprite_frames.animations(export_familiar.sprite_frames(*export_familiar.sheet(content, order)))
            gone = sheet_order.read(order)[0]
            order.write_text(order.read_text().replace(f"\n{gone}\n", f"\n- {gone}\n"))
            content = [o for o in content if o["name"] != gone]
            for o in content:
                if o["type"] == "animation":
                    o["frames"] = [frame for frame in o["frames"] if frame != gone] or o["frames"]
            after = sprite_frames.animations(export_familiar.sprite_frames(*export_familiar.sheet(content, order)))
            for name, animation in after.items():
                with self.subTest(animation=name):
                    self.assertEqual(animation, before[name]._replace(frames=[f for f in before[name].frames if f.box != (0, 0, 24, 24)]))


class Growth(unittest.TestCase):
    """The drill on the level of the exporters' lists: no picture is drawn."""

    def test_every_animation_that_was_there_stays_the_same(self):
        for key, source, sheet in sheets():
            with self.subTest(sheet=sheet), tempfile.TemporaryDirectory() as work:
                order = Path(work) / "order.txt"
                shutil.copy(GEN / f"{sheet}_order.txt", order)
                path = GEN / f"{sheet}_frames.tres"
                before, text = sprite_frames.animations(path), grown(key, source, (ROOT / "art/pxl" / source).read_text())
                made = frames_text(key, source, text, order)
                after = sprite_frames.animations(made)
                self.assertEqual(set(after) - set(before), set(NEW), "the three new ones are there")
                for name, animation in before.items():
                    self.assertEqual(after[name], animation, f"{name} of {sheet} changed when the sheet grew")
                self.assertEqual(sheet_order.read(order)[:len(sheet_order.read(GEN / f"{sheet}_order.txt"))],
                                 sheet_order.read(GEN / f"{sheet}_order.txt"), "the order only got longer")
                # A pack made of the grown file says the same of the old animations as one made of the file of today.
                res = str(path.relative_to(ROOT))
                old, new = packing.animation_of(res, path.read_text()), packing.animation_of(res, made)
                for name in before:
                    self.assertEqual(new["animations"][name], old["animations"][name])

    def test_the_drill_is_red_for_a_sheet_in_the_order_of_the_alphabet(self):
        """Without the written order the familiar's frames move, so the drill can see that."""
        with tempfile.TemporaryDirectory() as work:
            text = grown_objects((ROOT / "art/pxl/characters/familiar.pxl").read_text(), [24, 24])
            made = frames_text("familiar", "characters/familiar.pxl", text, Path(work) / "none_order.txt")
            self.assertNotEqual(sprite_frames.animation(made, "walk_right"),
                                sprite_frames.animation(GEN / "familiar/familiar_frames.tres", "walk_right"))


def copy_project(folder):
    """What the exporters need, beside each other as in the repository."""
    for part in ("scripts", "art/pxl"):
        shutil.copytree(ROOT / part, folder / part, ignore=shutil.ignore_patterns("__pycache__"))
    for order in GEN.rglob("*_order.txt"):
        (folder / order.relative_to(ROOT)).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(order, folder / order.relative_to(ROOT))
    shutil.copy(ROOT / "pxl.toml", folder / "pxl.toml")


def export_all(folder):
    environment = os.environ | {"PYTHONDONTWRITEBYTECODE": "1"}
    for script in ("export_familiar.py", "export_player.py"):
        subprocess.run([sys.executable, f"scripts/{script}", PXL], cwd=folder, check=True, env=environment,
                       stdout=subprocess.DEVNULL)
    subprocess.run([sys.executable, "-c", f"import export_battle; export_battle.export({PXL!r})"], cwd=folder / "scripts",
                   check=True, env=environment, stdout=subprocess.DEVNULL)


def points(folder, pattern):
    """The attachment points of every animation of these sources, as build_pixel_assets.py reads them."""
    done = subprocess.run([sys.executable, "-c", "import json, sys; sys.path.insert(0, 'scripts'); import build_pixel_assets as b\n"
                           f"print(json.dumps(b.atlas({pattern!r}).get('animations', {{}})))"],
                          cwd=folder, check=True, capture_output=True, text=True, env=os.environ | {"PYTHONDONTWRITEBYTECODE": "1"})
    return {name: animation.get("points") for name, animation in json.loads(done.stdout).items()}


class Picture:
    """The pixels of a sheet: with Pillow if it is there, which is quicker, or without."""

    def __init__(self, path):
        try:
            from PIL import Image
        except ImportError:
            import pixels
            self.rows = pixels.read(path.read_bytes())[2]
            self.image = None
        else:
            self.image = Image.open(path).convert("RGBA")

    def part(self, box):
        x, y, w, h = box
        if self.image is not None:
            return self.image.crop((x, y, x + w, y + h)).tobytes()
        return b"".join(row[x * 4:(x + w) * 4] for row in self.rows[y:y + h])


@unittest.skipUnless(PXL or NEEDS_PXL, "Pixelsrc is not here; the drill above went as far as the lists")
class GrowthDrawn(unittest.TestCase):
    """The whole drill: every sheet is drawn again, and every old animation shows the same pixels."""

    @classmethod
    def setUpClass(cls):
        if not PXL:
            raise AssertionError("NOKOMON_PXL_DRILL=1 and Pixelsrc is not on the PATH")
        cls.work = tempfile.TemporaryDirectory()
        cls.before, cls.after = Path(cls.work.name) / "before", Path(cls.work.name) / "after"
        for folder in (cls.before, cls.after):
            copy_project(folder)
        for key, source, _ in sheets():
            path = cls.after / "art/pxl" / source
            path.write_text(grown(key, source, path.read_text()))
        for folder in (cls.before, cls.after):
            export_all(folder)

    @classmethod
    def tearDownClass(cls):
        cls.work.cleanup()

    def same_pixels(self, sheet, pictures=None):
        before = sprite_frames.animations(self.before / f"assets/gen/{sheet}_frames.tres")
        after = sprite_frames.animations(self.after / f"assets/gen/{sheet}_frames.tres")
        for picture in pictures or [f"{sheet}.png"]:
            old, new = Picture(self.before / "assets/gen" / picture), Picture(self.after / "assets/gen" / picture)
            for name, animation in before.items():
                # The same place too: whatever cut it out before, a pack, an old build or a count, still finds it.
                self.assertEqual([(f.box, old.part(f.box), f.seconds) for f in animation.frames],
                                 [(f.box, new.part(f.box), f.seconds) for f in after[name].frames], f"{name} in {picture}")
                self.assertEqual((animation.speed, animation.loop), (after[name].speed, after[name].loop))

    def test_old_animations_show_the_same_pixels(self):
        for _, _, sheet in sheets():
            with self.subTest(sheet=sheet):
                self.same_pixels(sheet)

    def test_the_marks_of_the_familiar_stay_over_the_same_frames(self):
        marks = [f"familiar/mark_{mark}.png" for mark in export_familiar.MARKS]
        self.same_pixels("familiar/familiar", ["familiar/familiar.png", *marks])
        for portrait in ("familiar_portrait.png", *(f"familiar/portrait_mark_{mark}.png" for mark in export_familiar.MARKS)):
            self.assertEqual((self.before / "assets/gen" / portrait).read_bytes(), (self.after / "assets/gen" / portrait).read_bytes())

    def test_attachment_points_stay_for_each_animation_and_frame(self):
        for pattern in ("characters/familiar.pxl", "creatures/mossling*.pxl", "creatures/antlermoth*.pxl"):
            with self.subTest(sources=pattern):
                before, after = points(self.before, pattern), points(self.after, pattern)
                self.assertTrue(before)
                for name, value in before.items():
                    self.assertEqual(after[name], value, name)

    def test_a_live_drawing_of_one_more_animation_changes_no_other(self):
        import drawing
        before = drawing.read_sources(ROOT)
        name = "characters/familiar.pxl"
        now = drawing.Sources(before.texts | {name: grown("familiar", name, before.texts[name])}, before.config)
        made = drawing.Drawer(PXL, ROOT / "scripts").draw(ROOT, drawing.Plan(before, now))
        old = sprite_frames.animations(GEN / "familiar/familiar_frames.tres")
        new = sprite_frames.animations(made["assets/gen/familiar/familiar_frames.tres"].decode())
        for animation, shown in old.items():
            self.assertEqual(new[animation], shown, animation)
        # And the frames of today are drawn where they were.
        drawn = Path(self.work.name) / "live.png"
        drawn.write_bytes(made["assets/gen/familiar/familiar.png"])
        live, today = Picture(drawn), Picture(GEN / "familiar/familiar.png")
        for animation, shown in old.items():
            self.assertEqual([live.part(f.box) for f in shown.frames], [today.part(f.box) for f in shown.frames], animation)


if __name__ == "__main__":
    unittest.main()
