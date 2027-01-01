# The guide and the closing scene

**The guide** (`src/game/story_guide.gd`): `StoryGuide.line(party, world_state)`
returns one short hint for the present step, from the party and facts alone. The
steps follow [the play-through](story.md):

| Step | Present while |
| --- | --- |
| Meet the familiar | there is no `familiar_name` |
| First friend | nobody has joined yet |
| Two fit | fewer than two in the party can battle |
| The pool | not `brackenewt_joined`, and not yet past the rival |
| The lesson | not `adaptation_glow` |
| More friends | not ready for the rival, or after him for the guardian; fewer than five in the party, and somebody in the wild has not joined yet |
| Practice | not ready, and company enough |
| Rest | ready, but too tired now |
| The rival | not `rival_beaten` |
| The Hollow | not `guardian_calmed` |
| The sluice | no `water_goes_to`; needs no fit party |
| The burrow | the water is decided, or one stone is gone, and not `adaptation_burrow` |
| The stump | as the burrow, with `adaptation_burrow` and not `den_found` |
| The moss | the water is decided, the den is found, and not `adaptation_track` |
| The shelter | as the moss, with `adaptation_track` and not `shelter_open` |
| The jetty | the water is decided, `shelter_open`, and not `adaptation_swim` |
| The crossing | as the jetty, with `adaptation_swim` and not `pond_stone_read` |
| The evening | as the crossing, with `pond_stone_read` and not `pond_ferry_seen` |
| The boulder | as the evening, with `pond_ferry_seen` and not `adaptation_move` |
| The dead tree | as the boulder, with `adaptation_move` and no `hollow_tree_fell` |
| The graves | as the dead tree, with `hollow_tree_fell` and not `adaptation_reveal` |
| The seventh stone | as the graves, with `adaptation_reveal` and not `graves_stone_laid` |
| The mill, or the pool | as the stone, with `graves_stone_laid` and not `spirit_seen_wader`; it names the place where the water is |
| The fen | as that, with `spirit_seen_wader` and not `fen_crossed` |
| The farms | the water is decided, `fen_crossed`, and not `farms_found` |
| Both sides | `farms_found`, no `old_path_goes`, and the farmer or the orchard keeper is not heard |
| The old path | both are heard, and not `old_path_herd_seen` |
| The gate | the herd was seen too, and no `old_path_goes` |
| Landmarks | `old_path_goes` is set, and one of the four `landmark_` facts is missing |
| The ditch | all four are there, and not `farms_ditch_open` |
| Gliding | as the ditch, with `farms_ditch_open` and not `adaptation_glide` |
| The sand pit | as gliding, with `adaptation_glide` and not `glided_sand` |
| The cleft | as the sand pit, with `glided_sand` and not `glided_cleft` |
| Listening | the cleft is crossed too, and not `adaptation_listen` |
| Free play | all of that is done |

"Ready" is `Readiness.of(party, world_state, encounter)` (`src/game/readiness.gd`) with
the `ready_margin` of the encounter; `test_readiness.gd` compares it with real battles.
The line for more friends tells where the nearest one is, by how it looks in its picture and
by something that stands near its home: the green one by the signpost, the orange one west of
the pool. `test_story_guide.gd` holds each line that sends somebody to a creature to a landmark
near its spawn and to the colors of its picture.

The first one that holds counts, but a calm guardian leads straight to the sluice.
The pool may be left out (**Proposal**). The burrow, the stump, the moss, the shelter,
the pond, what can be moved, the graves, the farms, the three gaps and listening are no part of
the story. The guide names them once the story is over; before that, only to those who have
moved a stone, and then ahead of the pool and all that follows, because it is nearer and
half done (**Proposal**). A line names an act and a place, for somebody who does not
know the game (**Proposal**). It is true whoever is there at the moment, names no level
and no key, has at most 62 letters so that it fits into the satchel, and says nothing of
either decision. `test_story_guide.gd` knows act and place of every step.

**From where one stands** (**Proposal**). At the farms the line at the top speaks only of what
is there: of the steps in `StoryGuide.AT_THE_FARMS`, of Lambcap on the pasture for whoever
looks for a friend, and of the hay instead of the clinic for the tired. About everything else it
is quiet (`StoryGuide.line_at()`), and comes again in the town. Whoever asks, in the satchel,
the pause menu or the questions of the field journal ("Where do I go next?", marked `goal` in
`tools/knowledge/players.toml`), hears the whole goal everywhere.

All four ask the session: `GameSession.goal()`, and `goal_at_top()` for the line at the top. It
adds what only the world knows, whether the next friend is tired after a battle
(`WildCreatures.is_resting()`). While it is, the goal is to practice in Fernwood; otherwise it
names the creature, because more than one may look like that. Nobody has recorded those words, so
the voice is silent there. `test_wild_creatures.gd` holds the four to the same words.

`notice.text` in `Main` (`src/ui/notice/notice_line.gd`) shows whatever is put there
for six seconds of play; when it is empty, a changed hint takes its place, and only then
the lines of `notice.add()` that wait, one after the other. News that was
seen for two seconds does not come back after a talk, a hint does (**Proposal**). A hint
that another line, such as "Satchel closed.", pushes out before its six seconds are over comes
back after that line. And the same hint comes back once after `REMIND_SECONDS`, a minute of
walking in which no line was shown: never more often, and never while a talk, the satchel or a
battle covers the world, because only walking counts (**Proposal**).

**The closing scene** (`src/world/features/closing.gd`) follows once the sluice has
had its say after `water_goes_to` is set: the town, the pool, then the party by
name. It is played once and not saved; whoever quits during it goes on in the open
world (**Proposal**). What the words speak of can be seen while they stand there: Corin
walks in before he speaks at the sluice, the familiar runs along the wet stones (or
drinks), and the view of the pool lies so low that the bank is clear of the text. That view
goes over the lower edge of the world. There the forest goes on, with ground, trees and the
edge of the Hollow (`WorldScenery.forest_beyond()`). It is always there: at the lower edge
the view of the player goes on over it too, so far that the player stands above the line with
the keys and the controls on the glass (`WorldCamera`). Where the view cannot go on, at the
lower edge of the farms, the line with the keys lets the player show through, as the controls do.

A new game is one without a save: the familiar feature then plays the opening
scene and sets `familiar_name`. A save without that fact gets the default name.
A test or tool that starts `Main` without a save and wants no opening scene sets
the fact on `main.session.world_state` before adding `Main` to the tree.
