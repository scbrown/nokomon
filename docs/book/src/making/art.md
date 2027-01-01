# Art

One source pixel is the same size everywhere in a scene. In the world it is 3 x 3
world units, `ExplorationWorld.PIXEL := 3`, for the ground, buildings, people,
creatures and features alike: no other scale, and positions on whole multiples
of 3 for things that stand still. The player is then 72 units tall and a creature
96. In battle one whole-number scale fits both sides. The two player-authored
sprites have a finer grain; they take the whole-number scale that comes closest
in size to the creatures around them, in battle a whole number of screen pixels. Creatures are drawn looking left; in battle
the player's are mirrored, with what they wear, to face the opponent. (**Proposal**: 3 keeps the present map
and makes people readable at 1280 x 720.)

The authored floor picture of Fernwood is also the owner's. It is drawn unchanged at
its own size, one unit to a pixel, which makes its grain 3 to 4 units. Plants cover its
border.

## Sizes, sight and one hand

A door is at least 24 source pixels high, so that people fit through it: a house
is 96 x 88 source pixels and covers the same ground as before.

Tiles are 32 x 32,
people and the familiar 24 x 24, creatures 32 x 32, evolved creatures 48 x 48,
the guardian 64 x 64. Palettes are `earthy.pxl` in the world and `battle_ui.pxl`
in battle. `earthy.pxl` has no blue, so `world/water.pxl` adds a few muted water
colors of its own, and `world/farm_ground.pxl` four greens for the meadow. The setting is
about 1900: no robots, no modern electronics. The
Ampust and Srmimilghel sprites are the owner's work and are never redrawn.

**Nothing hides anybody.** What is tall and stands in front of the player or a creature is
see-through for as long as it covers more than a little of them (`SeeThrough`). Where several
stand in front of one another, such as the trees at the edge of the Hollow, each lets more
through, so that all of them together let through as much as one alone; a tree of the Hollow
counts twice, for its dark and its lit picture. A creature in front of the player is see-through
in the same way, but creatures in front of one another stay whole. That is its `modulate`; a
creature that comes, goes or is faint for a reason of its own sets its `self_modulate`.
`WorldArt.stand()` takes care of that for every picture of 24 source pixels or more.
Whoever must be seen is in the group `SeeThrough.SEEN`. A node whose tall things stay where
they are for good joins `SeeThrough.ROOTED`: then they are looked up by their place and cost
nothing while nobody is near. All others are looked at in every frame.

**In a talk the player hides nobody** (**Proposal**). When a talk begins and the player stands
in front of somebody, they step back by themselves, to the nearest open place where no more
than a tenth of anybody is hidden, still facing them (`MakingRoom`). It is at most 24 source
pixels away, and where there is no such place they go to the best one. People are in the
group `MakingRoom.PEOPLE`, which `WorldArt.person()` puts them in.

**Words in the world lie under nothing.** They are a `WorldWords`, which is told in every step
where it belongs. It stays inside the view and goes the shortest way up, down or aside until
it is clear of the buttons, the line of keys and the notice line, and where there is room also
of people and creatures. Whatever covers a part of the world is in the group `WorldWords.COVERS`. Never draw
words into the world by hand. The automatic player reports words that are covered
(`tests/play/README.md`).

**They never lie on each other either**, whichever features have something to say at once.
Whoever began first keeps their place, and a later line takes the nearest free one. In a
window without room for all of them the newest line stands, and the others wait: their time
does not run, and they come back. While somebody talks all of them wait, and what was read
almost to its end is over. So a feature never looks whether another one is speaking. It
calls `say()` for a line that stands for some seconds, or `keep()` in every step for one that
is true for now, and asks `is_saying()` instead of `visible`.

One hand drew it all, so these hold for every new picture in the world:

- Whoever lives, everything that grows as large as a bush, and the locomotive have an
  outline of one pixel in ink, `#172422`: the silhouette moved one pixel up, down, left
  and right, which leaves the corners open. Lights, feelers and glowing cracks may
  touch the edge. Grass, flowers and reeds are too thin for an outline. Buildings,
  furniture and what is made of wood have dark timber instead, `#3d281f` or `#38271f`.
- Light comes from the top left.
- The forest floor is `#396858`. No creature has that color, because it then looks as
  if it had holes; green ones are shaded with `#6f9d55` or `#285f52`.
- A shadow takes its color from the ground: `#173f39` on forest floor and grass,
  `#5a4534` in town, `#38271f` on boards. It has whole source pixels like all the rest.
  Everybody who moves about has a small one, drawn by the game (`WorldArt.cast_shadow`
  for people and the familiar), and nobody has one where no light is.
- Battles have the same ink. A color that is nearly one of the palette is that color.
- What is worn at the neck goes around its wearer. A round creature has its own cut of
  each, `<cosmetic>_<creature>` in `accessories/neckwear_cuts.pxl`; the common one in
  the middle of a round body looks like an open mouth. A new round creature, or a new
  cosmetic for the neck, needs such cuts too. Glasses sit on the eyes, which are somewhere
  else in every creature, so they have a cut for each.
- A cosmetic has to be seen on whoever wears it. The first neckerchief had the green of
  Mossling and is madder red now, a color that no creature has; its ID and its files are
  still called `green_neckerchief`, because saves know it by that (**Proposal**).
- Ampust and Srmimilghel were drawn by a player on a finer grid, and nothing is painted
  into their pictures. Where a cosmetic sits on them is in `points.json` beside each
  picture, their cuts are in `accessories/hand_drawn_cuts.pxl`, and what lies outside
  `neck_area` is not drawn, so that a scarf ends where the body does. What they wear has
  the pixels of the creatures beside them: 3 in the world, 2 in a battle (**Proposal**).
- No row of a creature is empty between its head and its feet, in any frame.

## Where new pictures go

Each art set is one `.pxl` file and one marked block in `pxl.toml`. Add images
only under your own mark, so that sets can be made at the same time.

## One more animation

The game asks for every animation by its name, such as `walk_right`, and nothing outside
the exporters counts frames on a sheet. The sheets of the player, the familiar with its
marks, and the creatures in battle are laid out by `scripts/export_player.py`,
`export_familiar.py` and `export_battle.py`. Each keeps the order of its frames in
`<sheet>_order.txt` beside the sheet in `assets/gen/`: a new frame goes to the end, and
those there stay where they are. Taking a frame out is a step of its own: write `- `
before its name, and its place stays empty.

To add one, draw its frames and the animation in the source, run its exporter and commit
the sheet, its `_frames.tres` and the longer order. Python reads a frame by name with
`scripts/sprite_frames.py`. Then run:

    python3 tests/test_animation_growth.py
    python3 tests/test_animation_names.py

The first grows every such sheet with three animations, first, in the middle and last in
the alphabet, and holds every old one to the same frames, places, pixels and speed; with
Pixelsrc it draws them too. The second holds that every name the code asks for is there.
