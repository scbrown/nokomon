#!/usr/bin/env python3
"""Every animation that the game asks for is there, and nothing counts frames on a sheet that grows.

Names are read from the code as it writes them, "idle_down" or put together as "walk_" + a
direction, which then must be there in all four directions. A name that is missing fails
here, instead of showing the wrong picture or none in the game.

A sheet that grows is one that an exporter lays out (the player, the familiar and its marks,
the creatures in battle). Outside the exporters only these files may name its picture, each
for its reason; all of them read the frames by name. Other sheets keep their places because
each place is written by hand in the source, and a test below holds the hand-made cuts of
the people to those places.
"""
import json
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "scripts"))
import sprite_frames  # noqa: E402

DIRECTIONS = ("down", "up", "left", "right")
PEOPLE = sorted(path.name.removesuffix("_frames.tres") for path in (ROOT / "assets/people").glob("*_frames.tres"))
FRAMES = {"player": ROOT / "assets/gen/player/player_frames.tres", "familiar": ROOT / "assets/gen/familiar/familiar_frames.tres"}
FRAMES |= {person: ROOT / f"assets/people/{person}_frames.tres" for person in PEOPLE}

# Who is shown by the animations that a file asks for, where the line itself does not say it.
SHOWN_BY = {
    "src/world/player_controller.gd": ["player"],
    "src/ui/start/evening_town.gd": ["player"],  # the traveler wears the player's frames
    # Those who walk through their day, as src/game/people_day.gd lists them.
    "src/world/folk.gd": re.findall(r'^\t&"(\w+)": \{', (ROOT / "src/game/people_day.gd").read_text(), re.MULTILINE),
    "src/world/world_art.gd": PEOPLE,
    "src/world/features/rival.gd": ["corin"],
    "src/world/features/sluice.gd": ["corin"],
    "src/world/features/hollow_caps.gd": ["gatherer"],
    "src/world/interiors/clinic_inside.gd": ["doctor"],
    "src/world/features/milliner.gd": ["milliner"],
    # Poses that are given to the familiar.
    "src/world/features/familiar.gd": ["familiar"],
    "src/world/heavy_thing.gd": ["familiar"],
    "src/world/features/boulder.gd": ["familiar"],
    "src/world/features/listening.gd": ["familiar"],
    "src/world/features/air_lesson.gd": ["familiar"],
    "src/ui/party/familiar_card.gd": ["familiar"],
}
# A line that shows an animation, or sends somebody to take a pose; in the files above also one that gives a pose.
PLAYS = re.compile(r"WorldArt\.play\(|\.play(\.bind)?\(|send_to\(|\.fly\(|\.carry\(|WorldArt\.person\(")
GIVES = re.compile(r'return "|pose = |POSE := ')
FAMILIAR = re.compile(r"familiar\.(send_to|fly|carry)\(|\bcompanion\b")
NAME = re.compile(r'&?"([a-z]+)_(down|up|left|right)"')
JOINED = re.compile(r'"([a-z]+)_"\s*\+')

COMPOSITION = re.compile(r"""["']?type["']?: ?["']composition["'], ?["']?name["']?: ?["'](\w+)["'](.*?)\]\}""", re.DOTALL)

# The pictures of sheets that grow, as code would name them.
GROWING = re.compile(r"(familiar/(familiar|mark_?\w*)\b|player/player\b|battle_motion/)")
EXPORTERS = {"scripts/export_familiar.py", "scripts/export_player.py", "scripts/export_battle.py"}
# Each file outside the exporters that names such a picture, and why that counts nothing.
MAY_NAME = {
    "src/game/familiar.gd": "lays the marks over the plain sheet with the regions that familiar_frames.tres gives each animation",
    "scripts/build_roadmap_timeline.py": "cuts its walkers and the small familiar with boxes read by name (sprite_frames.py)",
    "tests/tools/draw_battle_motion.py": "cuts each frame with the box read by name (sprite_frames.py)",
    "tests/test_roadmap.py": "grows a sheet on purpose and reads it by name",
    "tests/test_battle_motion.gd": "loads the SpriteFrames of each creature and plays them by name",
    "tests/test_packs.gd": "changes the SpriteFrames of a creature as a pack does, by name",
    "tests/test_pack_one_more_animation.gd": "gives SpriteFrames one more animation as a pack does, by name",
    "tests/tools/live_build.py": "changes a SpriteFrames as a pack does, by name",
    "tests/test_live_link.gd": "only asks that the picture is sent",
    "tests/test_picture_sources.py": "says which script makes the picture",
    "tests/test_knowledge_questions.py": "asks which file draws the picture",
    "tools/knowledge/facts.py": "says which source draws the picture",
    "tests/test_animation_growth.py": "the drill that grows these sheets",
    "tests/test_animation_names.py": "this test",
}


def code_files():
    for folder, endings in (("src", ("*.gd",)), ("scripts", ("*.py", "*.sh")), ("tools", ("*.py",)), ("tests", ("*.gd", "*.py"))):
        for ending in endings:
            yield from sorted((ROOT / folder).rglob(ending))


def asked():
    """(file, line number, who is shown, names) for each animation that the game asks for by its name."""
    for path in sorted((ROOT / "src").rglob("*.gd")):
        file = path.relative_to(ROOT).as_posix()
        for number, line in enumerate(path.read_text().splitlines(), 1):
            names = [f"{pose}_{way}" for pose, way in NAME.findall(line)]
            names += [f"{pose}_{way}" for pose in JOINED.findall(line) for way in DIRECTIONS]
            if not names or not (PLAYS.search(line) or (file in SHOWN_BY and GIVES.search(line))):
                continue
            person = re.search(r'WorldArt\.person\(self, "(\w+)"', line)
            who = ["familiar"] if FAMILIAR.search(line) else [person[1]] if person else SHOWN_BY.get(file)
            yield file, number, who, names


def familiar_poses():
    """What src/world/features/familiar.gd shows facing whichever way it goes: each of them in all four directions."""
    text = (ROOT / "src/world/features/familiar.gd").read_text()
    poses = set(re.findall(r'_show_as\("(\w+)"\)', text)) | set(re.findall(r'\("(\w+)" if is_afloat', text))
    resting = re.search(r"func _resting_pose\(\) -> String:\n((?:\t.*\n)+)", text)[1]
    poses |= set(re.findall(r'"(\w+)"', resting))
    # How it goes on an errand: send_to(..., gait), "walk" if nothing else is said.
    poses |= set(re.findall(r'gait := "(\w+)"', text))
    for path in (ROOT / "src").rglob("*.gd"):
        poses |= set(re.findall(r'_familiar\.send_to\(.*"\w+", "(\w+)"\)', path.read_text()))
    return poses


class NamesAsked(unittest.TestCase):
    def test_each_name_in_the_code_is_there(self):
        found = 0
        for file, number, who, names in asked():
            with self.subTest(at=f"{file}:{number}"):
                self.assertIsNotNone(who, f"{file}:{number} asks for {names[0]}: say in SHOWN_BY whose sheet that is")
                for sheet in who:
                    there = sprite_frames.animations(FRAMES[sheet])
                    for name in names:
                        found += 1
                        self.assertIn(name, there, f"{file}:{number} asks {sheet} for {name}")
        self.assertGreater(found, 100)

    def test_the_familiar_has_each_of_its_poses_in_four_directions(self):
        poses = familiar_poses()
        self.assertGreaterEqual(poses, {"walk", "sniff", "idle", "rest", "dig", "swim"})
        there = sprite_frames.animations(FRAMES["familiar"])
        for pose in sorted(poses):
            for way in DIRECTIONS:
                self.assertIn(f"{pose}_{way}", there)

    def test_the_familiar_has_points_for_each_animation_and_frame(self):
        """What it wears is placed by animation and frame, so each one needs its points."""
        points = json.loads((ROOT / "assets/gen/creature_points.json").read_text())["familiar"]
        for name, animation in sprite_frames.animations(FRAMES["familiar"]).items():
            with self.subTest(animation=name):
                self.assertIn(name, points)
                for point, places in points[name].items():
                    self.assertEqual(len(places), len(animation.frames), f"{point} of {name}")

    def test_each_creature_in_battle_has_what_it_is_asked_for(self):
        """creature_portrait.gd stands ready with stance or calm; one that waits first lowers. The others it asks
        with has_motion() and shows its key frame without them. What it wears needs points for every frame."""
        portrait = (ROOT / "src/battle/creature_portrait.gd").read_text()
        self.assertIn('_stance = &"stance" if Settings.shaking_and_flashes else &"calm"', portrait)
        points = json.loads((ROOT / "assets/gen/creature_points.json").read_text())["creatures"]
        for path in sorted((ROOT / "assets/gen/battle_motion").glob("*_frames.tres")):
            creature = path.name.removesuffix("_frames.tres")
            there = sprite_frames.animations(path)
            with self.subTest(creature=creature):
                self.assertLessEqual({"stance", "calm"}, set(there))
                if "waiting" in there:
                    self.assertIn("lower", there)
                if creature.startswith("antlermoth_guardian"):
                    continue  # nobody befriends it, so it wears nothing
                for name, animation in there.items():
                    for point, places in points[creature][f"{name}_motion"].items():
                        self.assertEqual(len(places), len(animation.frames), f"{point} of {name}")

    def test_a_missing_name_is_said_in_a_sentence(self):
        with self.assertRaisesRegex(LookupError, r"^player_frames.tres has no animation 'walk_sideways'; it has idle_down, "):
            sprite_frames.animation(FRAMES["player"], "walk_sideways")


class NoCounting(unittest.TestCase):
    def test_only_these_files_name_a_sheet_that_grows(self):
        for path in code_files():
            file = path.relative_to(ROOT).as_posix()
            if file in EXPORTERS:
                continue
            with self.subTest(file=file):
                if GROWING.search(path.read_text()):
                    self.assertIn(file, MAY_NAME, f"{file} names a sheet that grows: read its frames by name, from "
                                  "its _frames.tres (scripts/sprite_frames.py), and say in MAY_NAME why it counts nothing")
        for file in MAY_NAME:
            self.assertTrue((ROOT / file).exists(), file)

    def test_no_resource_by_hand_cuts_a_sheet_that_grows(self):
        for path in sorted({*ROOT.glob("src/**/*.tres"), *ROOT.glob("src/**/*.tscn"), *ROOT.glob("assets/**/*.tres")}):
            if path.is_relative_to(ROOT / "assets/gen"):
                continue  # what the exporters write
            with self.subTest(file=path.relative_to(ROOT).as_posix()):
                self.assertNotRegex(path.read_text(), r'path="res://assets/gen/' + GROWING.pattern + r'[^"]*\.png"')

    def test_a_named_frame_is_its_first_or_asked_for_by_seconds(self):
        """In the game a frame is the first of an animation, or the one that plays: never a number of one."""
        for path in sorted((ROOT / "src").rglob("*.gd")):
            with self.subTest(file=path.relative_to(ROOT).as_posix()):
                self.assertNotRegex(path.read_text(), r"get_frame_texture\([^,]+,\s*[1-9]")

    def test_the_people_are_cut_where_their_sheets_place_them(self):
        """Their sheets are compositions that write each frame's place by hand, so a new frame moves none;
        their SpriteFrames, written by hand too, must cut exactly those places."""
        layers = {}
        for source in (ROOT / "art/pxl/characters").glob("*.pxl"):
            for name, inside in COMPOSITION.findall(source.read_text()):
                layers[name] = {(int(x), int(y)) for x, y in re.findall(r'["\']?x["\']?: ?(\d+), ?["\']?y["\']?: ?(\d+)', inside)}
        for person in PEOPLE:
            for name, animation in sprite_frames.animations(FRAMES[person]).items():
                for frame in animation.frames:
                    sheet = frame.picture.removeprefix("res://assets/gen/").removesuffix(".png")
                    with self.subTest(person=person, animation=name):
                        self.assertIn(frame.box[:2], layers[sheet])
                        self.assertEqual(frame.box[2:], (24, 24))


if __name__ == "__main__":
    unittest.main()
