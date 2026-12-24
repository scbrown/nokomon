# Windows and whole pixels

**Whole pixels in every window** (`src/view/pixel_view.gd`). Everything is laid out for
1280 x 720, and at 1920 x 1080 a plain stretch would make a source pixel 4.5 screen
pixels: some drawn wider than others, and all of them shimmering when the view moves.
So each part takes a whole number of screen pixels that fits the window, and shows a
little more or less around it (`aspect = expand`, no black bars):

| Window | world and interface | one pixel of the battle view |
| --- | --- | --- |
| 390 x 800, 360 x 640 (upright) | 3, 2 (interface 1.5) | 1 |
| 640 x 360 | 2 (interface 1.5) | 1 |
| 1280 x 720, 1280 x 800, 1366 x 768 | 3 | 2 |
| 1600 x 900 | 3 | 2 |
| 1920 x 1080 | 4 | 3 |
| 2560 x 1440 | 6 | 4 |
| 2880 x 1800 | 6 | 4 |

- The interface goes down to the next whole pixel. In a window smaller than its layout
  it stays as large as fits instead, because words come before pixels there; its frames
  are then uneven. From 0.5 to 0.6 of the layout it is 0.5, where letters are whole. The
  window cannot be made smaller than that, 640 x 360 or 360 x 640. A browser's can, and
  there thin letters lose strokes.
- The world has the interface's pixel, so both have one grain. `WorldCamera` sets this
  with its zoom, draws larger where its limits would leave the window unfilled (the
  clinic's room at 1920 x 1080 has 5), and moves by whole screen pixels only. Use it for
  every camera in the world.
- The battle view is laid out in pixels of its own, two to a creature pixel, so it takes
  its own whole number and stands in the middle, with plain dark color around it. Only as
  far as the view shakes the backdrop goes on in its mirror image. Below 2 it goes by
  halves, and only the creatures stay whole.
- The start menu's picture fills the window at the next whole number.

**Upright windows** (**Proposal**). A window that is higher than wide has a layout of its
own, 720 x 1280. A screen calls `Upright.follow(self, _arrange)` and puts one above the
other what stands side by side otherwise; it is called again when the window is turned,
and nothing that was open closes. `BattleLayout` has every place of a battle twice, in a
view of 640 x 360 and one of 360 x 640. A new screen, command or box needs both.
`tests/test_upright.gd` opens every screen upright, and finds what is cut off or covered.

**Pictures use the free room** (**Proposal**), always in whole pixels:

- Upright, the chosen friend, or the familiar, stands large on the paper of the party screen
  and in what it wears (`LargePortrait`). The rows of the party where nobody is are folded
  away for that; at the sanctuary all are there, because a free place can be chosen.
- In the outfit lists the friend stands large in every window. While an accessory has the
  focus, the picture tries it on; nothing is worn before it is chosen.
- Upright, the picture on a page of the journal grows into what the words leave free. When a
  page is too full for the lowest windows, the words stand beside the picture instead.
- Upright, the list of the satchel is only as high as its rows, and the item below it gets
  the rest (`PictureRoom`).

`tests/test_large_pictures.gd` looks at all of them, with one friend to six and with full pages.

Godot's own `scale_mode = integer` was the other choice. It knows only whole multiples of
1280 x 720, so at 1920 x 1080 everything would be a third smaller, with half as much
again of the world on each side, and a smaller window would cut the interface off. A
camera zoom alone would leave the interface and the battle uneven.

Two things in the world stay uneven where its pixel is no multiple of 3: Srmimilghel
and the floor picture of Fernwood, whose grain is finer.
