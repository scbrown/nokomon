# Letters and frames

Every screen takes both from the project's theme,
`src/ui/theme/game_theme.tres`. A script names a look and sets no font, size, color or
frame of its own: `label.theme_type_variation = &"BrassLabel"`, or
`InventoryScreen.make_label(&"BrassLabel")`. Words that stand on the world itself use
`prompt_letters.tres` and `sign_letters.tres` beside it, which have an edge of ink.
`notice_letters.tres` is the same for the line at the top while its plate is thin.

The font is Galmuri, a free pixel font (SIL OFL 1.1; `assets/fonts/README.md`). The
battle had Open Sans without smoothing, which was never drawn for so few pixels: its
stems vary and small letters close up. Galmuri is drawn pixel by pixel at several sizes, so
small and large text are one hand, and it has the letters of all European languages for
names. At 24 it is the bold cut: the regular one has strokes of one pixel there too, which
looks thin in the long lines of the dialogue. Pixel Operator (CC0) lacks many of those, among them Ł, Ğ and Ş, and the other
free fonts looked at have one size only or are harder to read in long lines.

- A pixel of a letter is 2 x 2 units, so it is whole at 1280 x 720 and at 640 x 360;
  titles have 4 x 4 or more. Allowed sizes are therefore 16 and 32 or 40 (`galmuri7`),
  20 (`galmuri9`) and 24 (`galmuri11-bold`). The battle's view is shown at 2x and has 10 (`galmuri9`).
  At 1920 x 1080 the interface is drawn at 4/3, so there the strokes of letters are 2 or
  3 screen pixels wide. Letters of 3 units would be half as large again, and no
  screen has the room.
- The editor itself starts without the theme (`theme/custom.editor_hint`), because in a
  fresh checkout it would look for fonts and frames that it has yet to import.
- No capital is lower than those of the smooth letters that were there before.
- On a handheld at 1280 x 800 no letter is lower than 9 screen pixels, small ones such
  as `a` and `x` included. `tests/test_handheld.gd` measures every screen.
- The font has no letters outside Latin, Greek and Cyrillic; others show as a box.
- `tests/test_lettering.gd` reads the texts from the scripts and data and measures them
  where they are shown. A line of dialogue may fill four rows beside a portrait.
