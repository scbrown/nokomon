# The letters of the game

Galmuri 2.40.4 by Lee Minseo, from <https://github.com/quiple/galmuri>, under the SIL
Open Font License 1.1 ([OFL.txt](OFL.txt)). The licence is exported with the game.

| File | Drawn at | Used at 1280 x 720 |
| --- | --- | --- |
| `galmuri7.fnt` | 8 pixels | 16 for tags and small lines, 32 and 40 for titles |
| `galmuri9.fnt` | 10 pixels | 20 for most text; 10 in the battle, whose view is shown at 2x |
| `galmuri11-bold.fnt` | 12 pixels | 24 for the dialogue, menus and headings; the bold cut |

The files here are changed from the original: only the Latin, Greek and Cyrillic letters,
digits and signs are kept, as pictures of exactly the pixels that were drawn. Greek and
Cyrillic letters that the smallest size lacks come from the middle one. Make them again
from the TTF files of the release with

    python3 scripts/export_fonts.py <folder with the TTF files>
