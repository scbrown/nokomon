"""One sheet of creatures at rest beside every frame of their stance, and the same in black
below, so that one sees whether the outline alone tells who it is and that it is ready.

    python3 tests/tools/draw_battle_stances.py OUT.png 3 mirewarden mossbarrow

3 is the size of a pixel of a creature; the black ones stand below at a third of it, at
least 1. Needs Pillow.
"""
import sys

from PIL import Image

from draw_battle_motion import drawn_in_pixelsrc

GROUND = (92, 112, 86, 255)
INK = (15, 21, 20, 255)
GAP = 4


def row(creature, zoom):
    before, now = drawn_in_pixelsrc(creature)
    frames = [before["stance"][0][0]] + [frame for frame, _ in now["stance"]]
    small = max(1, zoom // 3)
    wide, high = (max(frame.size[side] for frame in frames) for side in (0, 1))
    sheet = Image.new("RGBA", (len(frames) * (wide + GAP) * zoom, high * (zoom + small) + 3 * GAP), GROUND)
    for index, frame in enumerate(frames):
        left = index * (wide + GAP) * zoom + (wide - frame.width) * zoom // 2
        large = frame.resize((frame.width * zoom, frame.height * zoom), Image.NEAREST)
        sheet.alpha_composite(large, (left, GAP + (high - frame.height) * zoom))
        black = Image.new("RGBA", frame.size, (0, 0, 0, 0))
        black.paste(INK, mask=frame.getchannel("A"))
        black = black.resize((frame.width * small, frame.height * small), Image.NEAREST)
        sheet.alpha_composite(black, (left, 2 * GAP + high * zoom + (high - frame.height) * small))
    return sheet


def main(out, zoom, creatures):
    rows = [row(creature, zoom) for creature in creatures]
    sheet = Image.new("RGBA", (max(r.width for r in rows), sum(r.height for r in rows)), GROUND)
    top = 0
    for picture in rows:
        sheet.alpha_composite(picture, (0, top))
        top += picture.height
    sheet.convert("RGB").quantize(64).save(out, optimize=True)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]), sys.argv[3:])
