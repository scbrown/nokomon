# One style

All the art of the game side by side in the running game, at its real size, and what
was wrong with it. In each comparison the first picture (left or top) is before and the
second is after.

## The sheets

[Creatures](sheets/creatures.png), [people and the familiar](sheets/people.png),
[town](sheets/town.png), [forest and pool](sheets/forest.png),
[Hollow](sheets/hollow.png), [clinic and sanctuary](sheets/clinic.png),
[icons](sheets/icons.png), [battle icons](sheets/battle-icons.png),
[battle](sheets/battle.png), frames of the [party](sheets/frames-party.png) and the
[satchel](sheets/frames-satchel.png). The groups are taken with

    godot --path . --script res://tests/tools/capture_style.gd -- <folder>

## Corrected, worst first

| | What was wrong | What was done | Picture |
| --- | --- | --- | --- |
| 1 | The player and the people had no outline. Creatures, trees and the familiar have one. The player's green coat sank into the forest floor. | One pixel of ink around every frame. | [people](before-after/people.png), [town](before-after/town.png) |
| 2 | The shade of Brackenewt and Mirewarden was exactly the color of the forest floor, so arms, legs and tail looked empty. The feet of Mossling and Mossbarrow had it too. | Shade in a lighter or darker green of the same palette. | [creatures](before-after/forest-colored-creatures.png) |
| 3 | The second idle frame of Mossling, Brackenewt and Cindervole had an empty row across the body, through which the ground flickered. | The row is filled. | [Mossling](before-after/gap-in-second-frame.png) |
| 4 | Cindervole and Kilnvole had a brown-gray outline and Gloamoth a blue-gray one. | Ink, as on the others. | [Cindervole and Kilnvole](before-after/creature-outline.png) |
| 5 | The apple tree of the sanctuary had a crown in the color of the grass and bars of light, unlike any tree of the forest. | The crown is built from the clumps of leaves of the oak. Trunk, size and apples stay. | [sanctuary](before-after/sanctuary.png) |
| 6 | Shelter, trough, straw and tree in the sanctuary threw brown shadows on grass. | The dark green that shadows have in the forest. | [sanctuary](before-after/sanctuary.png) |
| 7 | The locomotive had dark tyres but no outline on boiler, cab and chimney. | Ink around all of it; the picture is two pixels wider for that. | [locomotive](before-after/locomotive.png) |
| 8 | The lamp on the doctor's desk looked like an electric bulb. | An oil lamp: brass font, burner, flame, and a glass chimney open at the top. | [clinic](before-after/lamp-and-fern.png) |
| 9 | The potted fern had no outline, the aloe beside it has one. | Ink around the leaves. | [clinic](before-after/lamp-and-fern.png) |
| 10 | The green neckerchief had the color of the forest floor and looked like a hole in its wearer. | A darker green, with the brass clasp that its icon has. | [neckerchief](before-after/neckerchief-and-shadow.png) |
| 11 | The shadow under a creature was a smooth ellipse, finer than the pixels of everything else. | The same ellipse in whole source pixels. | [shadow](before-after/neckerchief-and-shadow.png) |

`tests/test_art_style.gd` holds most of this: the outline of every person and creature
and of the locomotive, no gaps, no creature and no neckerchief in the color of the
forest floor, shadows of whole pixels, and all that was corrected later. The rules are in the Art section of
`docs/design/mechanics.md`.

## Corrected later

These were found in the first round and left alone then.

| | What was wrong | What was done | Picture |
| --- | --- | --- | --- |
| 12 | Scarf, collar and neckerchief looked like an open mouth on the round creatures. | Each round creature has its own cut of each, which goes all the way around it. While it walks, its cloth stays on its lower half. | [every wearer, both frames](before-after/neckwear.png), [battle](before-after/neckwear-in-battle.png) |
| 13 | The paw was the sign for treats and for Instinct. | Treats have a biscuit. | [signs](before-after/signs.png) |
| 14 | The party screen had the satchel as its sign. | Two friends side by side. | [signs](before-after/signs.png) |
| 15 | People, the player and the familiar had no shadow. | A small one in whole source pixels, and none where the Hollow is dark. | [town](before-after/shadows.png), [Hollow](before-after/shadows-in-the-hollow.png) |
| 16 | Battle and its effects had a lighter ink, `#202c27`. | The ink of the world, `#172422`. | [battle](sheets/battle.png) |
| 17 | Cindervole, Kilnvole and Gloamoth had four colors that nearly equal colors of the palette. | The colors of the palette. | [creatures](sheets/creatures.png) |
| 18 | The aloe was lit from the right and had half an outline. | Lit from the left, with ink all around its leaves. | [aloe](before-after/aloe.png) |

The pictures of the neckwear are taken with

    godot --path . --resolution 1280x720 --script res://tests/tools/capture_neckwear.gd -- <folder>

## Found and left alone

- The line of help, the dialogue, the party and the satchel have smooth letters, and
  the dialogue has smooth round corners. The battle has pixel letters and pixel frames.
  Better are pixel letters everywhere, and the frames of the party screen for the
  dialogue: [battle](sheets/battle.png), [party](sheets/frames-party.png),
  [dialogue](../clinic-walk-in/1280x720/2-nests.png).
- Antlermoth has no shadow in the light of the familiar, other creatures do.

Not errors: Ampust and Srmimilghel have a finer grain and purer colors, and the floor
picture of the forest its own greens. They are the owner's and stay as they are. Rails
and fences have no outline at the ends, because they join. Nothing else in the sheets
looks later than 1900.

## Removed

Each name was looked for in `src`, `tests` and `scripts`. The old `town_house`,
`town_clinic`, `town_rail` and `town_fence` with their source `world/town.pxl`, and the
old small `lamp_dark` and `lamp_lit`. The game shows the ones from `world/scenery.pxl`.

Nothing in the game shows these either, but they are parts for later and stay: the
portraits of the messenger, the doctor and the mill keeper, the garden bed with squash,
and the ochre house with dark windows.
