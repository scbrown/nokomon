# A play-through of the whole story

- **web:** 37 steps done, 0 skipped, 0 failed; 17 battles; 37 minutes of play in 677 s; 0 engine errors and warnings

## First playable prototype

| Line of the vision | web |
| --- | --- |
| One settlement with a working clinic | done (familiar, town_before, heal, clinic_room) town_before [heal-doctor](touch/heal-doctor.png) |
| One nearby biome | done (mossling, pool_before, glow) glow-learned |
| Approximately six battle-capable creatures | done (six_species) six_species |
| A representative subset of the initial affinities | done (six_species) [four_moves-techniques](touch/four_moves-techniques.png) |
| A party of up to six, with one active creature at a time | done (full_party) [full_party](touch/full_party.png) |
| Four-move battles, including Instincts and creature-based healing | done (four_moves) [four_moves-techniques](touch/four_moves-techniques.png) four_moves-healing |
| One meaningful non-battle recruitment encounter | done (pool_before, brackenewt) [pool_before-free](touch/pool_before-free.png) brackenewt |
| The named familiar and one permanently unlocked adaptation | done (familiar, glow, hollow) [familiar-naming](touch/familiar-naming.png) hollow |
| Creature naming and a small set of head or neck cosmetics | done (name_friend, dress) [name_friend](touch/name_friend.png) dress-neck |
| One rival battle and one guardian encounter | done (corin, antlermoth) [corin-begins](touch/corin-begins.png) [antlermoth-begins](touch/antlermoth-begins.png) |
| One decision that visibly affects both the settlement and its ecosystem | done (decide, town_after, pool_after, decide_other, town_other, pool_other) [town_after](touch/town_after.png) [pool_after](touch/pool_after.png) |
| Desktop and browser builds | done (reopened, save, kept) [reopened](touch/reopened.png) [kept-world](touch/kept-world.png) |

## Steps in the web build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Look into the cold locomotive on the tracks in Brassleaf. | [menu](touch/menu.png) |
| Find the familiar and name it | done | 25 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | familiar-opening [familiar-naming](touch/familiar-naming.png) |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | town_before [town_before-mark](touch/town_before-mark.png) town_before-words |
| Befriend Mossling with a treat | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [mossling](touch/mossling.png) |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [name_friend](touch/name_friend.png) |
| Dress it | done: wears copper_goggles, green_neckerchief | 3 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | dress-head dress-neck |
| Look through the satchel and use something | done | 3 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | satchel-tools satchel-key-items satchel-treats satchel-cosmetics satchel-materials satchel-used |
| Use every key once, and see their line go away | done: before: TAP PAUSE | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | keys-some-left keys-gone |
| Read about it in the Field Journal | done | 2 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [journal](touch/journal.png) |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [two_fit](touch/two_fit.png) |
| Get hurt and heal at the clinic | done | 37 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [heal-battle-cindervole](touch/heal-battle-cindervole.png) heal-hurt [heal-doctor](touch/heal-doctor.png) |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | [clinic_room-room](touch/clinic_room-room.png) clinic_room-sanctuary clinic_room-shelter |
| Free the pool from its snags | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | pool_before-choked [pool_before-free](touch/pool_before-free.png) |
| Befriend Brackenewt without a battle | done | 19 s | 0 | Ampust (Ampust) 6, Tuffet (Mossling) 3, Puddle (Brackenewt) 5 | Stand still with Pip in the ferns north of the pool. | brackenewt |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 18 HP healed by moves | 206 s | 3 | Tuffet (Mossling) 4, Ampust (Ampust) 6, Puddle (Brackenewt) 6 | Stand still with Pip in the ferns north of the pool. | four_moves-battle-gloamoth [four_moves-techniques](touch/four_moves-techniques.png) four_moves-healing four_moves-battle-srmimilghel |
| Learn a move | done: 4 battles, Tuffet 4, Ampust 6, Puddle 6 to Tuffet 6, Ampust 7, Puddle 7 | 281 s | 4 | Tuffet (Mossling) 6, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Stand still with Pip in the ferns north of the pool. | learn_move-learned learn_move |
| Evolve a creature | done: 3 battles, Tuffet 6, Ampust 7, Puddle 7 to Tuffet 7, Ampust 8, Puddle 8 | 229 s | 3 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Stand still with Pip in the ferns north of the pool. | evolve-became evolve-became evolve |
| Learn the glow in the ferns | done | 14 s | 0 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Talk to Corin Vale where the path leaves town to the east. | glow-watching glow-learned |
| Fill the party with six friends | done | 135 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [full_party](touch/full_party.png) |
| Meet six kinds of creatures in battle or as friends | done: cindervole, ampust, gloamoth, mossling, srmimilghel, mossbarrow, mirewarden; affinities Fire, Ghost, Bug, Plant, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | six_species |
| Walk on, and close the game without a word to it | done | 6 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | walk_on |
| Open it again: all of it is still there | done: 0 units and 0 s of the last walk are missing | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [reopened](touch/reopened.png) |
| Sleep until the evening and walk about at night | done | 251 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | night-bed night-evening [night](touch/night.png) |
| Meet somebody in the rain | done: Mossling 4, won | 334 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | [rain](touch/rain.png) |
| Beat Corin | done | 197 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | corin-mark corin-meeting [corin-begins](touch/corin-begins.png) corin |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | hollow |
| Calm Antlermoth | done | 121 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | The roots have let go. Walk on to the far end of the Hollow. | antlermoth-meeting antlermoth-battle-antlermoth [antlermoth-begins](touch/antlermoth-begins.png) antlermoth |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [decide-question](touch/decide-question.png) decide-closing-brassleaf decide-closing-the-pool decide-closing-party decide-decided |
| Look at the town with the water | done | 17 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [town_after](touch/town_after.png) town_after-words |
| Look at the pool without the water | done | 14 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [pool_after](touch/pool_after.png) pool_after-words |
| Walk west to the farms | done | 24 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farms-signpost [farms](touch/farms.png) |
| Hear what the people there have to say | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farm_folk-farmer farm_folk-farmhand farm_folk-orchardist |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 |  | save-pause save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [kept-world](touch/kept-world.png) kept-party |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | decide_other-mark decide_other-question decide_other-closing-brassleaf decide_other-closing-the-pool decide_other-closing-party decide_other-decided |
| Look at the town without the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | town_other town_other-words |
| Look at the pool with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | pool_other pool_other-words |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| heal | Cindervole 4 | Ampust 5: 40/40 | Ampust 5: 16/40 | 3 | 15 s | won |
| four_moves | Gloamoth 5 | Tuffet 3: 34/34 | Puddle 5: 4/44 | 7 | 41 s | won |
| four_moves | Srmimilghel 4 | Tuffet 4: 36/36 | Puddle 6: 46/46 | 8 | 50 s | won |
| four_moves | Mossling 4 | Tuffet 4: 36/36 | Ampust 6: 42/42 | 7 | 45 s | won |
| learn_move | Cindervole 5 | Tuffet 4: 36/36 | Puddle 6: 33/46 | 5 | 28 s | won |
| learn_move | Gloamoth 6 | Tuffet 5: 38/38 | Puddle 7: 18/48 | 7 | 43 s | won |
| learn_move | Srmimilghel 5 | Tuffet 5: 38/38 | Tuffet 5: 6/38 | 10 | 58 s | won |
| learn_move | Mossling 5 | Tuffet 5: 38/38 | Tuffet 6: 3/40 | 6 | 40 s | won |
| evolve | Cindervole 6 | Tuffet 6: 40/40 | Puddle 8: 42/50 | 5 | 31 s | won |
| evolve | Gloamoth 7 | Tuffet 6: 40/40 | Puddle 8: 54/60 | 7 | 39 s | won |
| evolve | Srmimilghel 6 | Tuffet 6: 40/40 | Tuffet 7: 12/42 | 11 | 64 s | won |
| full_party | Cindervole 6 | Tuffet 7: 52/52 | Tuffet 7: 52/52 | 2 | 8 s | befriended |
| full_party | Srmimilghel 6 | Tuffet 7: 52/52 | Tuffet 7: 49/52 | 2 | 10 s | befriended |
| full_party | Gloamoth 7 | Tuffet 7: 49/52 | Tuffet 8: 9/54 | 7 | 38 s | befriended |
| rain | Mossling 4 | Tuffet 8: 54/54 | Tuffet 8: 53/54 | 2 | 14 s | won |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6, Brackenewt 6 | Tuffet 8: 54/54 | Tuffet 10: 53/58 | 23 | 137 s | won |
| antlermoth | Antlermoth 13 | Tuffet 10: 58/58 | Puddle 12: 68/68 | 8 | 55 s | won |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.
