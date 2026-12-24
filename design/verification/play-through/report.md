# A play-through of the whole story

- **linux:** 37 steps done, 0 skipped, 0 failed; 17 battles; 36 minutes of play in 383 s; 0 engine errors and warnings
- **web:** 37 steps done, 0 skipped, 0 failed; 17 battles; 36 minutes of play in 592 s; 0 engine errors and warnings

## First playable prototype

| Line of the vision | linux | web |
| --- | --- | --- |
| One settlement with a working clinic | done (familiar, town_before, heal, clinic_room) [town_before](linux/town_before.png) [heal-doctor](linux/heal-doctor.png) | done (familiar, town_before, heal, clinic_room) [town_before](web/town_before.png) [heal-doctor](web/heal-doctor.png) |
| One nearby biome | done (mossling, pool_before, glow) [glow-learned](linux/glow-learned.png) | done (mossling, pool_before, glow) [glow-learned](web/glow-learned.png) |
| Approximately six battle-capable creatures | done (six_species) [six_species](linux/six_species.png) | done (six_species) [six_species](web/six_species.png) |
| A representative subset of the initial affinities | done (six_species) [four_moves-techniques](linux/four_moves-techniques.png) | done (six_species) [four_moves-techniques](web/four_moves-techniques.png) |
| A party of up to six, with one active creature at a time | done (full_party) [full_party](linux/full_party.png) | done (full_party) [full_party](web/full_party.png) |
| Four-move battles, including Instincts and creature-based healing | done (four_moves) [four_moves-techniques](linux/four_moves-techniques.png) [four_moves-healing](linux/four_moves-healing.png) | done (four_moves) [four_moves-techniques](web/four_moves-techniques.png) [four_moves-healing](web/four_moves-healing.png) |
| One meaningful non-battle recruitment encounter | done (pool_before, brackenewt) [pool_before-free](linux/pool_before-free.png) [brackenewt](linux/brackenewt.png) | done (pool_before, brackenewt) [pool_before-free](web/pool_before-free.png) [brackenewt](web/brackenewt.png) |
| The named familiar and one permanently unlocked adaptation | done (familiar, glow, hollow) [familiar-naming](linux/familiar-naming.png) [hollow](linux/hollow.png) | done (familiar, glow, hollow) [familiar-naming](web/familiar-naming.png) [hollow](web/hollow.png) |
| Creature naming and a small set of head or neck cosmetics | done (name_friend, dress) [name_friend](linux/name_friend.png) [dress-neck](linux/dress-neck.png) | done (name_friend, dress) [name_friend](web/name_friend.png) [dress-neck](web/dress-neck.png) |
| One rival battle and one guardian encounter | done (corin, antlermoth) [corin-begins](linux/corin-begins.png) [antlermoth-begins](linux/antlermoth-begins.png) | done (corin, antlermoth) [corin-begins](web/corin-begins.png) [antlermoth-begins](web/antlermoth-begins.png) |
| One decision that visibly affects both the settlement and its ecosystem | done (decide, town_after, pool_after, decide_other, town_other, pool_other) [town_after](linux/town_after.png) [pool_after](linux/pool_after.png) | done (decide, town_after, pool_after, decide_other, town_other, pool_other) [town_after](web/town_after.png) [pool_after](web/pool_after.png) |
| Desktop and browser builds | done (reopened, save, kept) [reopened](linux/reopened.png) [kept-world](linux/kept-world.png) | done (reopened, save, kept) [reopened](web/reopened.png) [kept-world](web/kept-world.png) |

## Steps in the linux build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Look into the cold locomotive on the tracks in Brassleaf. | [menu](linux/menu.png) |
| Find the familiar and name it | done | 25 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | familiar-opening [familiar-naming](linux/familiar-naming.png) |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | [town_before](linux/town_before.png) town_before-mark town_before-words |
| Befriend Mossling with a treat | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | mossling |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [name_friend](linux/name_friend.png) |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [dress-head](linux/dress-head.png) [dress-neck](linux/dress-neck.png) |
| Look through the satchel and use something | done | 3 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | satchel-tools satchel-key-items satchel-treats satchel-cosmetics satchel-materials satchel-used |
| Use every key once, and see their line go away | done: before: ESC PAUSE | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | keys-some-left keys-gone |
| Read about it in the Field Journal | done | 2 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | journal |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | two_fit |
| Get hurt and heal at the clinic | done | 36 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | heal-battle-cindervole heal-hurt [heal-doctor](linux/heal-doctor.png) |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | clinic_room-room clinic_room-sanctuary clinic_room-shelter |
| Free the pool from its snags | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | pool_before-choked [pool_before-free](linux/pool_before-free.png) |
| Befriend Brackenewt without a battle | done | 21 s | 0 | Ampust (Ampust) 6, Tuffet (Mossling) 3, Puddle (Brackenewt) 5 | Stand still with Pip in the ferns north of the pool. | [brackenewt](linux/brackenewt.png) |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 18 HP healed by moves | 199 s | 3 | Tuffet (Mossling) 4, Ampust (Ampust) 6, Puddle (Brackenewt) 6 | Stand still with Pip in the ferns north of the pool. | four_moves-battle-gloamoth [four_moves-techniques](linux/four_moves-techniques.png) [four_moves-healing](linux/four_moves-healing.png) four_moves-battle-srmimilghel |
| Learn a move | done: 4 battles, Tuffet 4, Ampust 6, Puddle 6 to Tuffet 6, Ampust 7, Puddle 7 | 271 s | 4 | Tuffet (Mossling) 6, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Stand still with Pip in the ferns north of the pool. | learn_move-learned learn_move |
| Evolve a creature | done: 3 battles, Tuffet 6, Ampust 7, Puddle 7 to Tuffet 7, Ampust 8, Puddle 8 | 221 s | 3 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Stand still with Pip in the ferns north of the pool. | evolve-became evolve-became evolve |
| Learn the glow in the ferns | done | 13 s | 0 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Talk to Corin Vale where the path leaves town to the east. | glow-watching [glow-learned](linux/glow-learned.png) |
| Fill the party with six friends | done | 133 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [full_party](linux/full_party.png) |
| Meet six kinds of creatures in battle or as friends | done: cindervole, ampust, gloamoth, mossling, srmimilghel, mossbarrow, mirewarden; affinities Fire, Ghost, Bug, Plant, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [six_species](linux/six_species.png) |
| Walk on, and close the game without a word to it | done | 7 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [walk_on](linux/walk_on.png) |
| Open it again: all of it is still there | done: 0 units and 0 s of the last walk are missing | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [reopened](linux/reopened.png) |
| Sleep until the evening and walk about at night | done | 251 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | night-bed night-evening [night](linux/night.png) |
| Meet somebody in the rain | done: Mossling 4, won | 333 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [rain](linux/rain.png) |
| Beat Corin | done | 189 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | corin-mark corin-meeting [corin-begins](linux/corin-begins.png) corin |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | [hollow](linux/hollow.png) |
| Calm Antlermoth | done | 119 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | The roots have let go. Walk on to the far end of the Hollow. | antlermoth-meeting antlermoth-battle-antlermoth [antlermoth-begins](linux/antlermoth-begins.png) antlermoth |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [decide-question](linux/decide-question.png) decide-closing-brassleaf decide-closing-the-pool decide-closing-party decide-decided |
| Look at the town with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [town_after](linux/town_after.png) town_after-words |
| Look at the pool without the water | done | 14 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [pool_after](linux/pool_after.png) pool_after-words |
| Walk west to the farms | done | 24 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farms-signpost [farms](linux/farms.png) |
| Hear what the people there have to say | done | 53 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farm_folk-farmer farm_folk-farmhand farm_folk-orchardist |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 |  | save-pause [save-start-menu](linux/save-start-menu.png) |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [kept-world](linux/kept-world.png) [kept-party](linux/kept-party.png) |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | decide_other-mark decide_other-question decide_other-closing-brassleaf decide_other-closing-the-pool decide_other-closing-party decide_other-decided |
| Look at the town without the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [town_other](linux/town_other.png) town_other-words |
| Look at the pool with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [pool_other](linux/pool_other.png) pool_other-words |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| heal | Cindervole 4 | Ampust 5: 40/40 | Ampust 5: 16/40 | 3 | 14 s | won |
| four_moves | Gloamoth 5 | Tuffet 3: 34/34 | Puddle 5: 4/44 | 7 | 39 s | won |
| four_moves | Srmimilghel 4 | Tuffet 4: 36/36 | Puddle 6: 46/46 | 8 | 46 s | won |
| four_moves | Mossling 4 | Tuffet 4: 36/36 | Ampust 6: 42/42 | 7 | 42 s | won |
| learn_move | Cindervole 5 | Tuffet 4: 36/36 | Puddle 6: 33/46 | 5 | 27 s | won |
| learn_move | Gloamoth 6 | Tuffet 5: 38/38 | Puddle 7: 18/48 | 7 | 42 s | won |
| learn_move | Srmimilghel 5 | Tuffet 5: 38/38 | Tuffet 5: 6/38 | 10 | 54 s | won |
| learn_move | Mossling 5 | Tuffet 5: 38/38 | Tuffet 6: 3/40 | 6 | 37 s | won |
| evolve | Cindervole 6 | Tuffet 6: 40/40 | Puddle 8: 42/50 | 5 | 30 s | won |
| evolve | Gloamoth 7 | Tuffet 6: 40/40 | Puddle 8: 54/60 | 7 | 37 s | won |
| evolve | Srmimilghel 6 | Tuffet 6: 40/40 | Tuffet 7: 12/42 | 11 | 59 s | won |
| full_party | Cindervole 6 | Tuffet 7: 52/52 | Tuffet 7: 52/52 | 2 | 8 s | befriended |
| full_party | Srmimilghel 6 | Tuffet 7: 52/52 | Tuffet 7: 49/52 | 2 | 9 s | befriended |
| full_party | Gloamoth 7 | Tuffet 7: 49/52 | Tuffet 8: 9/54 | 7 | 36 s | befriended |
| rain | Mossling 4 | Tuffet 8: 54/54 | Tuffet 8: 53/54 | 2 | 14 s | won |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6, Brackenewt 6 | Tuffet 8: 54/54 | Tuffet 10: 53/58 | 23 | 128 s | won |
| antlermoth | Antlermoth 13 | Tuffet 10: 58/58 | Puddle 12: 68/68 | 8 | 53 s | won |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.

## Steps in the web build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Look into the cold locomotive on the tracks in Brassleaf. | [menu](web/menu.png) |
| Find the familiar and name it | done | 25 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | [familiar-opening](web/familiar-opening.png) [familiar-naming](web/familiar-naming.png) |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | [town_before](web/town_before.png) [town_before-mark](web/town_before-mark.png) [town_before-words](web/town_before-words.png) |
| Befriend Mossling with a treat | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [mossling](web/mossling.png) |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [name_friend](web/name_friend.png) |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [dress-head](web/dress-head.png) [dress-neck](web/dress-neck.png) |
| Look through the satchel and use something | done | 3 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [satchel-tools](web/satchel-tools.png) [satchel-key-items](web/satchel-key-items.png) [satchel-treats](web/satchel-treats.png) [satchel-cosmetics](web/satchel-cosmetics.png) [satchel-materials](web/satchel-materials.png) [satchel-used](web/satchel-used.png) |
| Use every key once, and see their line go away | done: before: ESC PAUSE | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [keys-some-left](web/keys-some-left.png) [keys-gone](web/keys-gone.png) |
| Read about it in the Field Journal | done | 2 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [journal](web/journal.png) |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [two_fit](web/two_fit.png) |
| Get hurt and heal at the clinic | done | 36 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [heal-battle-cindervole](web/heal-battle-cindervole.png) [heal-hurt](web/heal-hurt.png) [heal-doctor](web/heal-doctor.png) |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [clinic_room-room](web/clinic_room-room.png) [clinic_room-sanctuary](web/clinic_room-sanctuary.png) [clinic_room-shelter](web/clinic_room-shelter.png) |
| Free the pool from its snags | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [pool_before-choked](web/pool_before-choked.png) [pool_before-free](web/pool_before-free.png) |
| Befriend Brackenewt without a battle | done | 21 s | 0 | Ampust (Ampust) 6, Tuffet (Mossling) 3, Puddle (Brackenewt) 5 | Stand still with Pip in the ferns north of the pool. | [brackenewt](web/brackenewt.png) |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 18 HP healed by moves | 199 s | 3 | Tuffet (Mossling) 4, Ampust (Ampust) 6, Puddle (Brackenewt) 6 | Stand still with Pip in the ferns north of the pool. | [four_moves-battle-gloamoth](web/four_moves-battle-gloamoth.png) [four_moves-techniques](web/four_moves-techniques.png) [four_moves-healing](web/four_moves-healing.png) [four_moves-battle-srmimilghel](web/four_moves-battle-srmimilghel.png) |
| Learn a move | done: 4 battles, Tuffet 4, Ampust 6, Puddle 6 to Tuffet 6, Ampust 7, Puddle 7 | 271 s | 4 | Tuffet (Mossling) 6, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Stand still with Pip in the ferns north of the pool. | [learn_move-learned](web/learn_move-learned.png) [learn_move](web/learn_move.png) |
| Evolve a creature | done: 3 battles, Tuffet 6, Ampust 7, Puddle 7 to Tuffet 7, Ampust 8, Puddle 8 | 221 s | 3 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Stand still with Pip in the ferns north of the pool. | [evolve-became](web/evolve-became.png) [evolve-became](web/evolve-became.png) [evolve](web/evolve.png) |
| Learn the glow in the ferns | done | 13 s | 0 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Talk to Corin Vale where the path leaves town to the east. | [glow-watching](web/glow-watching.png) [glow-learned](web/glow-learned.png) |
| Fill the party with six friends | done | 133 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [full_party](web/full_party.png) |
| Meet six kinds of creatures in battle or as friends | done: cindervole, ampust, gloamoth, mossling, srmimilghel, mossbarrow, mirewarden; affinities Fire, Ghost, Bug, Plant, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [six_species](web/six_species.png) |
| Walk on, and close the game without a word to it | done | 7 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [walk_on](web/walk_on.png) |
| Open it again: all of it is still there | done: 0 units and 0 s of the last walk are missing | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [reopened](web/reopened.png) |
| Sleep until the evening and walk about at night | done | 251 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [night-bed](web/night-bed.png) [night-evening](web/night-evening.png) [night](web/night.png) |
| Meet somebody in the rain | done: Mossling 4, won | 333 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [rain](web/rain.png) |
| Beat Corin | done | 189 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | [corin-mark](web/corin-mark.png) [corin-meeting](web/corin-meeting.png) [corin-begins](web/corin-begins.png) [corin](web/corin.png) |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | [hollow](web/hollow.png) |
| Calm Antlermoth | done | 119 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | The roots have let go. Walk on to the far end of the Hollow. | [antlermoth-meeting](web/antlermoth-meeting.png) [antlermoth-battle-antlermoth](web/antlermoth-battle-antlermoth.png) [antlermoth-begins](web/antlermoth-begins.png) [antlermoth](web/antlermoth.png) |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [decide-question](web/decide-question.png) [decide-closing-brassleaf](web/decide-closing-brassleaf.png) [decide-closing-the-pool](web/decide-closing-the-pool.png) [decide-closing-party](web/decide-closing-party.png) [decide-decided](web/decide-decided.png) |
| Look at the town with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [town_after](web/town_after.png) [town_after-words](web/town_after-words.png) |
| Look at the pool without the water | done | 14 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [pool_after](web/pool_after.png) [pool_after-words](web/pool_after-words.png) |
| Walk west to the farms | done | 24 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [farms-signpost](web/farms-signpost.png) [farms](web/farms.png) |
| Hear what the people there have to say | done | 53 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [farm_folk-farmer](web/farm_folk-farmer.png) [farm_folk-farmhand](web/farm_folk-farmhand.png) [farm_folk-orchardist](web/farm_folk-orchardist.png) |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 |  | [save-pause](web/save-pause.png) [save-start-menu](web/save-start-menu.png) |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [kept-world](web/kept-world.png) [kept-party](web/kept-party.png) |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [decide_other-mark](web/decide_other-mark.png) [decide_other-question](web/decide_other-question.png) [decide_other-closing-brassleaf](web/decide_other-closing-brassleaf.png) [decide_other-closing-the-pool](web/decide_other-closing-the-pool.png) [decide_other-closing-party](web/decide_other-closing-party.png) [decide_other-decided](web/decide_other-decided.png) |
| Look at the town without the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [town_other](web/town_other.png) [town_other-words](web/town_other-words.png) |
| Look at the pool with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [pool_other](web/pool_other.png) [pool_other-words](web/pool_other-words.png) |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| heal | Cindervole 4 | Ampust 5: 40/40 | Ampust 5: 16/40 | 3 | 14 s | won |
| four_moves | Gloamoth 5 | Tuffet 3: 34/34 | Puddle 5: 4/44 | 7 | 39 s | won |
| four_moves | Srmimilghel 4 | Tuffet 4: 36/36 | Puddle 6: 46/46 | 8 | 46 s | won |
| four_moves | Mossling 4 | Tuffet 4: 36/36 | Ampust 6: 42/42 | 7 | 42 s | won |
| learn_move | Cindervole 5 | Tuffet 4: 36/36 | Puddle 6: 33/46 | 5 | 27 s | won |
| learn_move | Gloamoth 6 | Tuffet 5: 38/38 | Puddle 7: 18/48 | 7 | 42 s | won |
| learn_move | Srmimilghel 5 | Tuffet 5: 38/38 | Tuffet 5: 6/38 | 10 | 54 s | won |
| learn_move | Mossling 5 | Tuffet 5: 38/38 | Tuffet 6: 3/40 | 6 | 37 s | won |
| evolve | Cindervole 6 | Tuffet 6: 40/40 | Puddle 8: 42/50 | 5 | 30 s | won |
| evolve | Gloamoth 7 | Tuffet 6: 40/40 | Puddle 8: 54/60 | 7 | 37 s | won |
| evolve | Srmimilghel 6 | Tuffet 6: 40/40 | Tuffet 7: 12/42 | 11 | 59 s | won |
| full_party | Cindervole 6 | Tuffet 7: 52/52 | Tuffet 7: 52/52 | 2 | 8 s | befriended |
| full_party | Srmimilghel 6 | Tuffet 7: 52/52 | Tuffet 7: 49/52 | 2 | 9 s | befriended |
| full_party | Gloamoth 7 | Tuffet 7: 49/52 | Tuffet 8: 9/54 | 7 | 36 s | befriended |
| rain | Mossling 4 | Tuffet 8: 54/54 | Tuffet 8: 53/54 | 2 | 14 s | won |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6, Brackenewt 6 | Tuffet 8: 54/54 | Tuffet 10: 53/58 | 23 | 128 s | won |
| antlermoth | Antlermoth 13 | Tuffet 10: 58/58 | Puddle 12: 68/68 | 8 | 53 s | won |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.
