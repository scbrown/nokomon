"""Animated pictures of how creatures move in battle, without starting the game: on the left
as it was with only the resting frames and one key frame for each pose, on the right as it
is now, at the speed of the game.

    python3 tests/tools/draw_battle_motion.py OUT.gif 2 strike,hit mossling levinback

2 is the size of a pixel of a creature, or for the two drawn by hand 1 is used. The moments
are any of: strike, hit, instinct, spent, calm, and for antlermoth_guardian also waiting. The frames and their durations are read from
assets/gen/battle_motion, and the numbers of the moved ones from src/battle/moved_picture.gd.
Needs Pillow. The movement over the ground is that of src/battle/battle_actor.gd.
"""
import ast
import math
from pathlib import Path
import re
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
GEN = ROOT / "assets/gen"
STEP = 20  # milliseconds
IDLE = 500
MOMENTS = {
    "strike": [("stance", 2300), ("windup", 550), ("strike", 100), ("back", 200), ("stance", 1500)],
    "hit": [("hit", 300), ("stance", 1200)],
    "instinct": [("instinct", 1700), ("stance", 800)],
    "spent": [("spent", 1100)],
    "calm": [("calm", 3600)],
    # Only the guardian: it lowers its crown, waits, and answers a blow.
    "waiting": [("stance", 1220), ("lower", 600), ("waiting", 3000), ("hit", 300), ("windup", 550), ("strike", 100), ("back", 200), ("stance", 1220)],
}
MARGIN = 4
# The guardian is drawn under a longer name, but its key frames are not.
KEY_FRAMES = {"antlermoth_guardian": "antlermoth"}


def picture(path):
    return Image.open(path).convert("RGBA")


def ground():
    """The color of the ground of a battle in the forest."""
    return Image.open(GEN / "battle/backdrop_forest.png").convert("RGB").getpixel((462, 190))


def moved(image, width, height, lean):
    """As MovedPicture, but with the feet in the middle of the lower edge of a wide canvas."""
    used = image.crop(image.getbbox())
    size = round(used.width * width), round(used.height * height)
    used = used.resize(size, Image.NEAREST)
    result = Image.new("RGBA", (int(size[0] * 1.6) // 2 * 2, size[1] + 2))
    for row in range(size[1]):
        above = size[1] - 1 - row
        line = used.crop((0, row, size[0], row + 1))
        result.paste(line, (result.width // 2 - size[0] // 2 - round(above * lean), result.height - 1 - above))
    return result


def on_feet(image, rest):
    """The same canvas for a picture whose feet are where they are at rest."""
    box = rest.getbbox()
    result = Image.new("RGBA", (image.width * 2, box[3]))
    result.paste(image, (image.width - (box[0] + (box[2] - box[0]) // 2), 0))
    return result


def drawn_by_hand(creature):
    source = (ROOT / "src/battle/moved_picture.gd").read_text()
    numbers = dict(re.findall(r'\t&"(\w+)": (\[.*\]),\n', source))
    image = picture(ROOT / f"assets/creatures/{creature}/battle.png")
    rest = [(moved(image, 1, 1, 0), IDLE)]
    poses = {pose: [(moved(image, *ast.literal_eval(numbers[pose])), 400)]
             for pose in ("windup", "strike", "hit", "instinct", "spent")}
    stance = [(moved(image, *frame[:3]), round(frame[3] * 1000)) for frame in ast.literal_eval(numbers[creature])]
    calm = [(stance[int(frame)][0], 900) for frame in re.search(rf'CALM: .*&"{creature}": \[(\d), (\d)\]', source).groups()]
    return {"stance": rest, "calm": rest, "back": rest, **poses}, {"back": stance, **poses, "stance": stance, "calm": calm}


def drawn_in_pixelsrc(creature):
    sheet = picture(GEN / f"battle_motion/{creature}.png")
    resource = (GEN / f"battle_motion/{creature}_frames.tres").read_text()
    regions = [tuple(map(int, region)) for region in re.findall(r"Rect2\((\d+), (\d+), (\d+), (\d+)\)", resource)]
    first = picture(GEN / f"{creature}_idle_0.png")
    frames = [on_feet(sheet.crop((x, y, x + w, y + h)), first) for x, y, w, h in regions]
    now = {}
    for shown, name in re.findall(r'\{"frames": \[(.*?)\], "loop": \w+, "name": &"(\w+)"', resource):
        now[name] = [(frames[int(index) - 1], round(float(seconds) * 1000))
                     for seconds, index in re.findall(r'"duration": ([\d.]+), "texture": SubResource\("(\d+)"\)', shown)]
    rest = [(on_feet(picture(GEN / f"{creature}_idle_{index}.png"), first), IDLE) for index in range(2)]
    before = {pose: [(on_feet(picture(GEN / f"poses/{KEY_FRAMES.get(creature, creature)}_{pose}.png"), first), 400)]
              for pose in ("windup", "strike", "hit", "instinct", "spent")}
    if "waiting" in now:
        waits = [(on_feet(picture(GEN / f"{creature}_calmed.png"), first), IDLE)]
        before |= {"lower": waits, "waiting": waits}
    return {"stance": rest, "calm": rest, "back": rest, **before}, now


def frame_at(frames, time, loops):
    if loops:
        time %= sum(duration for _, duration in frames)
    for image, duration in frames:
        if time < duration:
            return image
        time -= duration
    return frames[-1][0]


def shift(what, time):
    """How far it is before its place, in pixels of a creature."""
    return {
        "windup": -4 * min(1, time / 120), "strike": -4 + 32 * time / 100, "back": 28 * (1 - time / 200),
        "hit": -4 * (1 - time / 300),
    }.get(what, 0)


def film(moments, creatures):
    """[image, milliseconds] of one pixel for a pixel."""
    drawings = [(drawn_by_hand if (ROOT / f"assets/creatures/{creature}").exists() else drawn_in_pixelsrc)(creature)
                for creature in creatures]
    heights = [max(image.height - image.getbbox()[1] for looks in both for frames in looks.values() for image, _ in frames) + 2 * MARGIN
               for both in drawings]
    everything = [image for both in drawings for looks in both for frames in looks.values() for image, _ in frames]
    to_the_left = max(image.width // 2 - image.getbbox()[0] for image in everything)
    to_the_right = max(image.getbbox()[2] - image.width // 2 for image in everything)
    # Room on the left for the way to the other one.
    place = to_the_left + 28 + MARGIN
    half = place + to_the_right + MARGIN + 4
    parts = [part for moment in moments for part in MOMENTS[moment]]
    shadow = picture(GEN / "battle/creature_shadow.png")
    result = []
    begin = 0
    for what, length in parts:
        for time in range(0, length, STEP):
            image = Image.new("RGBA", (half * 2, sum(heights) + MARGIN), (*ground(), 255))
            bottom = 0
            for both, height in zip(drawings, heights):
                bottom += height
                for side, looks in enumerate(both):
                    is_loop = what in ("stance", "calm", "waiting") or (side == 0 and what == "back")
                    drawn = frame_at(looks[what], begin + time if is_loop and side == 0 else time, is_loop)
                    feet = half * side + place - round(shift(what, time))
                    for part, y in ((shadow, bottom - 5), (drawn, bottom - drawn.height)):
                        image.paste(part, (feet - part.width // 2, y), part)
            if result and result[-1][0].tobytes() == image.tobytes():
                result[-1][1] += STEP
            else:
                result.append([image, STEP])
        begin += length
    return result


def save(out, zoom, frames):
    big = []
    for image, _ in frames:
        image = image.resize((image.width * zoom, image.height * zoom), Image.NEAREST).convert("RGB")
        draw = ImageDraw.Draw(image)
        font = ImageFont.load_default(12)
        draw.text((6, 3), "BEFORE", font=font, fill=(243, 230, 189))
        draw.text((image.width // 2 + 6, 3), "NOW", font=font, fill=(243, 230, 189))
        draw.line([(image.width // 2, 0), (image.width // 2, image.height)], fill=(23, 36, 34))
        big.append(image)
    some = [big[index * (len(big) - 1) // 5] for index in range(6)]
    strip = Image.new("RGB", (some[0].width, some[0].height * 6))
    for index, image in enumerate(some):
        strip.paste(image, (0, index * image.height))
    palette = strip.quantize(255)
    reduced = [image.quantize(palette=palette, dither=Image.Dither.NONE) for image in big]
    reduced[0].save(out, save_all=True, append_images=reduced[1:], duration=[time for _, time in frames], loop=0,
                    optimize=False, disposal=1)


if __name__ == "__main__":
    save(sys.argv[1], int(sys.argv[2]), film(sys.argv[3].split(","), sys.argv[4:]))
