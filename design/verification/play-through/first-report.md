# A play-through of the whole story

As `tests/play/play_story.py` wrote it at the first play. Its pictures have made room for
those of [the newest play](README.md); [first.md](first.md) says what was found.

- **linux:** 28 steps done, 0 skipped, 0 failed; 20 battles; 28 minutes of play in 125 s; 0 engine errors and warnings
- **web:** 28 steps done, 0 skipped, 0 failed; 20 battles; 28 minutes of play in 106 s; 0 engine errors and warnings

## First playable prototype

| Line of the vision | linux | web |
| --- | --- | --- |
| One settlement with a working clinic | done (familiar, town_before, heal) | done (familiar, town_before, heal) |
| One nearby biome | done (mossling, pool_before, glow) | done (mossling, pool_before, glow) |
| Approximately six battle-capable creatures | done (six_species) | done (six_species) |
| A representative subset of the initial affinities | done (six_species) | done (six_species) |
| A party of up to six, with one active creature at a time | done (full_party) | done (full_party) |
| Four-move battles, including Instincts and creature-based healing | done (four_moves) | done (four_moves) |
| One meaningful non-battle recruitment encounter | done (pool_before, brackenewt) | done (pool_before, brackenewt) |
| The named familiar and one permanently unlocked adaptation | done (familiar, glow, hollow) | done (familiar, glow, hollow) |
| Creature naming and a small set of head or neck cosmetics | done (name_friend, dress) | done (name_friend, dress) |
| One rival battle and one guardian encounter | done (corin, antlermoth) | done (corin, antlermoth) |
| One decision that visibly affects both the settlement and its ecosystem | done (decide, town_after, pool_after, decide_other, town_other, pool_other) | done (decide, town_after, pool_after, decide_other, town_other, pool_other) |
| Desktop and browser builds | done (save, kept) | done (save, kept) |

## Steps in the linux build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Something stirs in the cold locomotive by the tracks. | |
| Find the familiar and name it | done | 13 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Befriend Mossling with a treat | done | 15 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Get hurt and heal at the clinic | done | 27 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Free the pool from its snags | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Befriend Brackenewt without a battle | done | 16 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4, Puddle (Brackenewt) 4 | Pip watches the pale moth above the ferns. | |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 13 HP healed by moves | 91 s | 2 | Tuffet (Mossling) 4, Ampust (Ampust) 5, Puddle (Brackenewt) 4 | Pip watches the pale moth above the ferns. | |
| Learn a move | done: 3 battles, Tuffet 4, Ampust 5, Puddle 4 to Tuffet 6, Ampust 6, Puddle 5 | 296 s | 3 | Tuffet (Mossling) 6, Ampust (Ampust) 6, Puddle (Brackenewt) 5 | Pip watches the pale moth above the ferns. | |
| Evolve a creature | done: 8 battles, Tuffet 6, Ampust 6, Puddle 5 to Tuffet 8, Ampust 7, Puddle 7 | 540 s | 8 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Pip watches the pale moth above the ferns. | |
| Learn the glow in the ferns | done | 11 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Corin Vale waits where the path leaves Brassleaf. | |
| Fill the party with six friends | done | 111 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7, Cindervole (Cindervole) 4, Srmimilghel (Srmimilghel) 4, Gloamoth (Gloamoth) 4 | Corin Vale waits where the path leaves Brassleaf. | |
| Meet six kinds of creatures in battle or as friends | done: mossling, ampust, cindervole, gloamoth, srmimilghel, mossbarrow, brackenewt; affinities Plant, Ghost, Bug, Fire, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7, Cindervole (Cindervole) 4, Srmimilghel (Srmimilghel) 4, Gloamoth (Gloamoth) 4 | Corin Vale waits where the path leaves Brassleaf. | |
| Beat Corin | done | 217 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Mirewarden) 9, Cindervole (Cindervole) 5, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 5 | The Hollow in the east is dark, but Pip glows now. | |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Mirewarden) 9, Cindervole (Cindervole) 5, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 5 | The Hollow in the east is dark, but Pip glows now. | |
| Calm Antlermoth | done | 115 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | The Hollow is calm. Its far roots have drawn back. | |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Look at the town with the water | done | 17 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Look at the pool without the water | done | 14 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 |  | |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Look at the town without the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |
| Look at the pool with the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| mossling | Mossling 4 | Ampust 5: 40/40 | Ampust 5: 40/40 | 1 | 4 s | befriended |
| heal | Cindervole 4 | Ampust 5: 40/40 | Ampust 5: 10/40 | 3 | 12 s | withdrawn |
| four_moves | Gloamoth 4 | Tuffet 4: 36/36 | Puddle 4: 2/42 | 7 | 40 s | won |
| four_moves | Srmimilghel 4 | Tuffet 4: 25/36 | Ampust 5: 10/40 | 8 | 42 s | won |
| learn_move | Mossling 4 | Tuffet 4: 36/36 | Tuffet 5: 6/38 | 16 | 118 s | won |
| learn_move | Cindervole 4 | Tuffet 5: 38/38 | Puddle 5: 20/44 | 5 | 30 s | won |
| learn_move | Gloamoth 4 | Tuffet 5: 38/38 | Puddle 5: 21/44 | 8 | 43 s | won |
| evolve | Srmimilghel 4 | Tuffet 6: 40/40 | Tuffet 6: 29/40 | 7 | 47 s | won |
| evolve | Mossling 4 | Tuffet 6: 29/40 | Tuffet 6: 21/40 | 7 | 53 s | won |
| evolve | Cindervole 4 | Tuffet 6: 40/40 | Puddle 6: 35/46 | 4 | 26 s | won |
| evolve | Gloamoth 4 | Tuffet 7: 42/42 | Puddle 6: 38/46 | 9 | 48 s | won |
| evolve | Srmimilghel 4 | Tuffet 7: 42/42 | Tuffet 7: 33/42 | 4 | 25 s | won |
| evolve | Mossling 4 | Tuffet 7: 33/42 | Tuffet 7: 33/42 | 8 | 60 s | won |
| evolve | Cindervole 4 | Tuffet 7: 33/42 | Puddle 7: 40/48 | 4 | 27 s | won |
| evolve | Gloamoth 4 | Tuffet 7: 42/42 | Puddle 7: 41/48 | 9 | 48 s | won |
| full_party | Cindervole 4 | Tuffet 8: 54/54 | Tuffet 8: 54/54 | 2 | 9 s | befriended |
| full_party | Srmimilghel 4 | Tuffet 8: 54/54 | Tuffet 8: 54/54 | 2 | 10 s | befriended |
| full_party | Gloamoth 4 | Tuffet 8: 54/54 | Tuffet 8: 52/54 | 4 | 20 s | befriended |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6 | Tuffet 8: 54/54 | Srmimilghel 6: 21/48 | 28 | 155 s | won |
| antlermoth | Antlermoth 10 | Tuffet 8: 54/54 | Tuffet 10: 38/58 | 6 | 43 s | won |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.

## Steps in the web build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Something stirs in the cold locomotive by the tracks. | menu |
| Find the familiar and name it | done | 13 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | familiar-opening familiar-naming |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | town_before town_before-words |
| Befriend Mossling with a treat | done | 15 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | mossling-battle-mossling |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | name_friend |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | dress-head dress-neck |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | two_fit |
| Get hurt and heal at the clinic | done | 27 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | heal-battle-cindervole heal-hurt heal-doctor |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | clinic_room-room clinic_room-sanctuary clinic_room-shelter |
| Free the pool from its snags | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | pool_before-choked pool_before-free |
| Befriend Brackenewt without a battle | done | 16 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4, Puddle (Brackenewt) 4 | Pip watches the pale moth above the ferns. | brackenewt |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 13 HP healed by moves | 91 s | 2 | Tuffet (Mossling) 4, Ampust (Ampust) 5, Puddle (Brackenewt) 4 | Pip watches the pale moth above the ferns. | four_moves-battle-gloamoth four_moves-healing four_moves-battle-srmimilghel |
| Learn a move | done: 3 battles, Tuffet 4, Ampust 5, Puddle 4 to Tuffet 6, Ampust 6, Puddle 5 | 296 s | 3 | Tuffet (Mossling) 6, Ampust (Ampust) 6, Puddle (Brackenewt) 5 | Pip watches the pale moth above the ferns. | learn_move-learned learn_move |
| Evolve a creature | done: 8 battles, Tuffet 6, Ampust 6, Puddle 5 to Tuffet 8, Ampust 7, Puddle 7 | 540 s | 8 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Pip watches the pale moth above the ferns. | evolve-became evolve |
| Learn the glow in the ferns | done | 11 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Corin Vale waits where the path leaves Brassleaf. | glow-watching glow-learned |
| Fill the party with six friends | done | 111 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7, Cindervole (Cindervole) 4, Srmimilghel (Srmimilghel) 4, Gloamoth (Gloamoth) 4 | Corin Vale waits where the path leaves Brassleaf. | full_party |
| Meet six kinds of creatures in battle or as friends | done: mossling, ampust, cindervole, gloamoth, srmimilghel, mossbarrow, brackenewt; affinities Plant, Ghost, Bug, Fire, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Brackenewt) 7, Cindervole (Cindervole) 4, Srmimilghel (Srmimilghel) 4, Gloamoth (Gloamoth) 4 | Corin Vale waits where the path leaves Brassleaf. | six_species |
| Beat Corin | done | 217 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Mirewarden) 9, Cindervole (Cindervole) 5, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 5 | The Hollow in the east is dark, but Pip glows now. | corin-meeting corin |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 7, Puddle (Mirewarden) 9, Cindervole (Cindervole) 5, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 5 | The Hollow in the east is dark, but Pip glows now. | hollow |
| Calm Antlermoth | done | 115 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | The Hollow is calm. Its far roots have drawn back. | antlermoth-meeting antlermoth-battle-antlermoth antlermoth |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | decide-question decide-closing-brassleaf decide-closing-the-pool decide-closing-party decide-decided |
| Look at the town with the water | done | 17 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | town_after town_after-words |
| Look at the pool without the water | done | 14 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | pool_after pool_after-words |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 |  | save-pause save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | kept-world kept-party |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | decide_other-question decide_other-closing-brassleaf decide_other-closing-the-pool decide_other-closing-party decide_other-decided |
| Look at the town without the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | town_other town_other-words |
| Look at the pool with the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 8, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 6 | Brassleaf and Fernwood go on. There is still much to see. | pool_other pool_other-words |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| mossling | Mossling 4 | Ampust 5: 40/40 | Ampust 5: 40/40 | 1 | 4 s | befriended |
| heal | Cindervole 4 | Ampust 5: 40/40 | Ampust 5: 10/40 | 3 | 12 s | withdrawn |
| four_moves | Gloamoth 4 | Tuffet 4: 36/36 | Puddle 4: 2/42 | 7 | 40 s | won |
| four_moves | Srmimilghel 4 | Tuffet 4: 25/36 | Ampust 5: 10/40 | 8 | 42 s | won |
| learn_move | Mossling 4 | Tuffet 4: 36/36 | Tuffet 5: 6/38 | 16 | 118 s | won |
| learn_move | Cindervole 4 | Tuffet 5: 38/38 | Puddle 5: 20/44 | 5 | 30 s | won |
| learn_move | Gloamoth 4 | Tuffet 5: 38/38 | Puddle 5: 21/44 | 8 | 43 s | won |
| evolve | Srmimilghel 4 | Tuffet 6: 40/40 | Tuffet 6: 29/40 | 7 | 47 s | won |
| evolve | Mossling 4 | Tuffet 6: 29/40 | Tuffet 6: 21/40 | 7 | 53 s | won |
| evolve | Cindervole 4 | Tuffet 6: 40/40 | Puddle 6: 35/46 | 4 | 26 s | won |
| evolve | Gloamoth 4 | Tuffet 7: 42/42 | Puddle 6: 38/46 | 9 | 48 s | won |
| evolve | Srmimilghel 4 | Tuffet 7: 42/42 | Tuffet 7: 33/42 | 4 | 25 s | won |
| evolve | Mossling 4 | Tuffet 7: 33/42 | Tuffet 7: 33/42 | 8 | 60 s | won |
| evolve | Cindervole 4 | Tuffet 7: 33/42 | Puddle 7: 40/48 | 4 | 27 s | won |
| evolve | Gloamoth 4 | Tuffet 7: 42/42 | Puddle 7: 41/48 | 9 | 48 s | won |
| full_party | Cindervole 4 | Tuffet 8: 54/54 | Tuffet 8: 54/54 | 2 | 9 s | befriended |
| full_party | Srmimilghel 4 | Tuffet 8: 54/54 | Tuffet 8: 54/54 | 2 | 10 s | befriended |
| full_party | Gloamoth 4 | Tuffet 8: 54/54 | Tuffet 8: 52/54 | 4 | 20 s | befriended |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6 | Tuffet 8: 54/54 | Srmimilghel 6: 21/48 | 28 | 155 s | won |
| antlermoth | Antlermoth 10 | Tuffet 8: 54/54 | Tuffet 10: 38/58 | 6 | 43 s | won |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.
