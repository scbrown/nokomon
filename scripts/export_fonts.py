#!/usr/bin/env python3
"""Turn the European letters of Galmuri into the game's bitmap fonts.

    python3 scripts/export_fonts.py <folder with the Galmuri TTF files>

assets/fonts/README.md says where Galmuri comes from. Needs Pillow and fontTools.
Each size becomes a BMFont, whose picture has exactly the pixels that were drawn, so
Godot neither smooths nor hints anything.
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "assets/fonts"
# Size of the drawing in pixels, and the room above and below the base line. It
# holds capitals with accents.
FONTS = {"Galmuri7": (8, 10, 2), "Galmuri9": (10, 12, 2), "Galmuri11-Bold": (12, 15, 3)}
# Latin, Greek and Cyrillic, punctuation, currencies and a few signs.
BLOCKS = [
    (0x20, 0x7E), (0xA0, 0x17F), (0x218, 0x21B), (0x386, 0x3CE), (0x400, 0x45F), (0x490, 0x491),
    (0x1E9E, 0x1E9E), (0x2010, 0x2026), (0x2030, 0x203A), (0x20AC, 0x20AC), (0x2116, 0x2122),
    (0x2190, 0x2193), (0x2212, 0x2212), (0x25CF, 0x25CF), (0x2605, 0x2606), (0x2665, 0x2665),
]
WIDTH = 512
# A few marks reach this far into the lines above and below, as the tails of letters do.
OVER = 2


def export(name: str, folder: Path) -> None:
    size, above, below = FONTS[name]
    # Galmuri7 has no Greek and Cyrillic; these letters come from the next size.
    drawings = []
    for source in dict.fromkeys([name, "Galmuri9"]):
        path = folder / f"{source}.ttf"
        drawings.append((TTFont(path).getBestCmap(), ImageFont.truetype(path, FONTS[source][0])))
    height = above + below
    row = OVER + height + OVER
    sheet = Image.new("L", (WIDTH, 2048))
    lines, x, y = [], 0, 0
    for code in (code for first, last in BLOCKS for code in range(first, last + 1)):
        font = next((font for known, font in drawings if code in known), None)
        if font is None:
            continue
        letter = Image.new("1", (3 * size, row))
        draw = ImageDraw.Draw(letter)
        draw.fontmode = "1"
        # A few accents reach out to the left.
        draw.text((size, OVER + above), chr(code), font=font, fill=1, anchor="ls")
        box = letter.getbbox() or (size, OVER, size, OVER)
        width, tall = box[2] - box[0], box[3] - box[1]
        if x + width > WIDTH:
            x, y = 0, y + row + 1
        sheet.paste(letter.crop(box).convert("L"), (x, y))
        lines.append(
            f"char id={code} x={x} y={y} width={width} height={tall}"
            f" xoffset={box[0] - size} yoffset={box[1] - OVER} xadvance={round(font.getlength(chr(code)))} page=0 chnl=15"
        )
        x += width + 1
    sheet = sheet.crop((0, 0, WIDTH, y + row))
    white = Image.new("L", sheet.size, 255)
    picture = name.lower() + ".png"
    Image.merge("RGBA", (white, white, white, sheet)).save(OUT / picture, optimize=True)
    head = [
        f'info face="{name}" size={size} bold={int("Bold" in name)} italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1'
        " padding=0,0,0,0 spacing=1,1 outline=0",
        f"common lineHeight={height} base={above} scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0"
        " alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
        f'page id=0 file="{picture}"',
        f"chars count={len(lines)}",
    ]
    (OUT / (name.lower() + ".fnt")).write_text("\n".join(head + lines) + "\n")
    print(f"{name}: {len(lines)} letters")


if __name__ == "__main__":
    for font_name in FONTS:
        export(font_name, Path(sys.argv[1]))
