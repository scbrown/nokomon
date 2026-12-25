# How a creature moves in battle

This is for whoever animates the next creature. Look at those that are done first:
[the pictures](../../../../design/verification/battle-motion/README.md). All of it is
**Proposal** until the owner has decided.

| Done | How it stands ready |
| --- | --- |
| Mossling | rocks like a boxer, its leaves laid back |
| Cindervole | hops from foot to foot |
| Levinback | chin over its paw, every quill leaning to the front |
| Galewit | hangs in the wind and beats its wings |
| Brackenewt | squats like a wrestler, one hand out, and beats its tail |
| Tarrier | plants its four feet and never moves them; hackles up, tail stiff |
| Gloamoth | hangs in the air with its head down, on fast wings |
| Lambcap | front low, back high, asks for a game of butting; the cap nods later |
| Sparchin | wiggles its hindquarters like a kitten about to pounce |
| Frazel | the dance of a stoat before its prey, a wave from the hips to the head |
| Kilnvole | head low in the ash, the shell held high like a shield |
| Antlermoth, the guardian | leans to one side with its arms raised, and waits behind its lowered crown |
| Mirewarden | on all fours, and only its tail does not keep still |
| Mossbarrow | points its leaves like horns; the sapling follows later |
| Ringram | scrapes one hoof behind its lowered horn |
| Drovewyrm | gets up off its belly and sets down one paw after the other |
| Hodmadross | tips its shell forward over its head like a shield |

In the world a creature stands quietly and breathes. In a battle it stands **ready**, and
between the key frames of its poses there are frames that lead from one to the next. The
colors, the size and the parts stay those of the creature. In the world and in the party
it stands as quietly as before.

The frames keep their own time. Whoever hurries through a battle leaves a pose sooner, so
nothing flickers, and no event takes longer than it did. With Shaking and Flashes turned off
a creature only breathes, slowly and without sparks, and its Instinct is one still picture.

## The frames

They are in `art/pxl/creatures/<id>_poses.pxl`, below the five key frames, and are named
after them. A key frame keeps its name without a number, because other things use it.

| Animation | Frames | What happens |
| --- | --- | --- |
| `<id>_stance_motion` | 4 to 6, goes on and on | stands ready, and more than its breath moves |
| `<id>_calm_motion` | 2 of the stance, 900 ms or more each | for players who turned off Shaking and Flashes |
| `<id>_windup_motion` | `windup_0`, `windup`, `windup_2` | gathers itself; the last frame stays until it goes |
| `<id>_strike_motion` | `strike_0`, `strike` | stretches out, then hits; the last frame stays |
| `<id>_back_motion` | `back_0`, `back_1` | on its way home, and lands in its stance |
| `<id>_hit_motion` | `hit_0`, `hit`, `hit_2` | is startled, is hit, catches itself |
| `<id>_instinct_motion` | `instinct_0`, `instinct`, `_2`, `_3` | gathers, then the last three again and again |
| `<id>_spent_motion` | `spent_0`, `spent_1`, `spent` | the knees give way, it sinks, it lies |

The game leaves this much time, and a battle never waits for a drawing:

| | Time |
| --- | --- |
| `windup` must be at its last frame | after 0.3 seconds |
| `strike` must be at its last frame | after 0.1 seconds |
| `back` must be over | after 0.2 seconds |
| `hit` must be over | after 0.3 seconds |
| `spent` must be at its last frame | after 0.3 seconds |

A stance takes 0.45 to 0.95 seconds, and that of a large creature 1 to 1.4. Give each
creature its own: Galewit beats its wings quickly, Mossling rocks like a boxer, Drovewyrm sets
down one paw after the other. No single frame of a stance stays longer than 0.25 seconds.

### The guardian waits

Antlermoth has two more, because the player answers to what it shows:

| Animation | Frames | What happens |
| --- | --- | --- |
| `antlermoth_guardian_lower_motion` | `lower_0` to `lower_2`, once | the crown goes down in front of the face |
| `antlermoth_guardian_waiting_motion` | `waiting_0` to `waiting_2`, again and again | it stays down, and the guardian looks out from behind it |

`BattleActor.take_stance(&"waiting")` starts them when its intent is a guard, and `&"ready"` ends
them. With Shaking and Flashes turned off the crown is down at once. Whoever has one of the two
needs the other, and the waiting outline too must differ from the resting one by a fifth.
Its file is `antlermoth_guardian_poses.pxl`. It wears nothing, so its frames need no points.

## What makes a stance good

1. **The outline alone tells it.** Fill the resting picture and the stance with black and lay
   them side by side in their own size. If you have to look twice, go further. At least a
   fifth of the two outlines must differ, and the workbench measures it.
2. **Low, but not flat.** The weight goes down and forward and the feet go apart, while the
   body keeps its shape. Mossling was first drawn so flat that it looked like a slug. Flat
   belongs to winding up, where it lasts a moment.
3. **Towards the other one.** Creatures are drawn looking left. Levinback has its chin over
   its paw, its hindquarters up and every quill leaning to the left.
4. **Something of its own moves**: a wave through the quills with a spark running along, leaves
   that follow a moment later, a hop from foot to foot, wings that hold it in the wind.
5. **What hangs comes later.** Ears, leaves and quills are one frame behind the body.
6. **The way there leads through.** `windup_0` lies between the stance and the wind-up, and
   `back_1`, `hit_2` between the pose and the first frame of the stance. A pose always
   begins and ends there.
7. **Feet stay on their line**, also when one of them is lifted. A creature that flies hangs
   its toes down to it.

Light must not flicker. No spark comes more often than three times a second, and the two
calm frames have none.

**Large ones have weight.** What makes them large is what stays behind: the stones on the back
of Drovewyrm lean a frame later than its body, the sapling of Mossbarrow swings on after it has
stopped. Move the heaviest part, because it is most of the outline. Hodmadross could stretch its
neck as far as it liked, and in black it was still a circle; it became a stance when the shell
went forward. A creature that rests on its belly only has to get up.

## Step by step

1. Draw `stance_0` with all its regions, and make the others from it with `extends`. Every
   frame needs `size`, `palette` and the points `head` and `neck` in its `metadata`.
2. Write the animations as the other creatures have them, with `frame_durations`.
3. `pxl validate --strict art/pxl/creatures/<id>_poses.pxl`, then
   `python3 scripts/build_pixel_assets.py`. It runs `scripts/export_battle.py`, which writes
   `assets/gen/battle_motion/<id>.png` and `<id>_frames.tres`, and it writes the points.
4. Set `battle_motion` in `src/data/creatures/<id>.tres` to `<id>_frames.tres`.
5. `python3 tests/tools/draw_battle_motion.py out.gif 2 strike,hit <id>` shows before beside
   now at the speed of the game, without starting it, and
   `python3 tests/tools/draw_battle_stances.py out.png 3 <id>` the stance beside the resting
   picture, also in black.
6. The workbench names what is wrong, and `tests/test_battle_poses.gd`,
   `test_attachment_points.gd` and `test_battle_motion.gd` hold it. Add the creature to
   `ANIMATED` in the last one.

A creature without `battle_motion` fights as before, with one key frame for each pose.

## The two drawn by hand

Ampust and Srmimilghel are never redrawn. `MovedPicture.STANCES` has their stance as
numbers: how wide, how high, how far it leans to the front, how long. The game leaves out,
repeats and moves whole pixels of the one picture, so no pixel is new. Ampust crouches with
its head low and pushes forward. Srmimilghel rocks from corner to corner. Their poses have no
frames in between.

## What Pixelsrc 0.14.1 made harder than it needs to be

| What happens | How it should be |
| --- | --- |
| `pxl render --format atlas` does not resolve `extends`: size and palette of the base are missing, although `validate --strict` finds nothing wrong. So each frame repeats them, and the sheets are rendered as compositions | the atlas uses the same resolved sprites as every other output |
| `intersect` beside a `base` is ignored, and nothing says so, while `subtract` beside a `base` works. Write `intersect:[shape, {from:'body'}]` alone | it cuts the base, or it is an error |
| `translate` of a group also moves a region that the same sprite draws anew, and offsets add up along `extends` | a region that is drawn anew stays where it is drawn |
| `metadata.points` do not go with `translate`, so each frame writes its points | a point can belong to a region and move with it |
| an outline has to be spelled out as the union of four moved copies | `outline: ink` on a region |
| a region of the base cannot be left out: after `extends:'a'` the glint in the eye of `a` is still there when the eye is shut. It has to be drawn again where something covers it, `glint:{points:[[9,19]],z:1}` | `glint: null` takes it away |
| a sprite has one `translate`, so the head cannot go down while the tail goes up: `translate:{by:[0,2],regions:['head']}` moves one group, and the other is drawn anew | a list of them, one for each group |
| the atlas has only a rate for an animation, not `frame_durations`, and there is no output for SpriteFrames | both are written, and `export_battle.py` becomes one line in `pxl.toml` |
| a shape with a coordinate below 0 is refused (`expected u32`), although `translate` may move it there. `{rect:[-1,0,4,4]}` has to become `{rect:[0,0,3,4]}` | a shape may begin outside, and the canvas cuts it |
| `{subtract:[a,b]}` without a `base` draws nothing. `validate` warns of an empty region, `render --strict` does not. Write `{base:a,subtract:[b]}` | it is an error that names the missing `base` |
| a composition rendered with `--strict` refuses a sprite that reaches over its edge even where the sprite is empty there: `[8,8]` with only `{rect:[0,0,4,4]}`, placed 4 from the right | only pixels that are drawn count |
