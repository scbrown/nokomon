# A play-through of the whole story

- **web:** 73 steps done, 0 skipped, 1 failed; 20 battles; 71 minutes of play in 1142 s; 0 engine errors and warnings

## First playable prototype

| Line of the vision | web |
| --- | --- |
| One settlement with a working clinic | done (familiar, town_before, heal, clinic_room) town_before heal-doctor |
| One nearby biome | done (mossling, pool_before, glow) glow-learned |
| Approximately six battle-capable creatures | done (six_species) six_species |
| A representative subset of the initial affinities | done (six_species) four_moves-techniques |
| A party of up to six, with one active creature at a time | done (full_party) full_party |
| Four-move battles, including Instincts and creature-based healing | done (four_moves) four_moves-techniques four_moves-healing |
| One meaningful non-battle recruitment encounter | done (pool_before, brackenewt) pool_before-free brackenewt |
| The named familiar and one permanently unlocked adaptation | done (familiar, glow, hollow) familiar-naming hollow |
| Creature naming and a small set of head or neck cosmetics | done (name_friend, dress) name_friend dress-neck |
| One rival battle and one guardian encounter | done (corin, antlermoth) corin-begins antlermoth-begins |
| One decision that visibly affects both the settlement and its ecosystem | failed (town_after) town_after pool_after |
| Desktop and browser builds | done (reopened, save, kept) reopened [kept-world](web-again/kept-world.png) |

## Steps in the web build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Look into the cold locomotive on the tracks in Brassleaf. | menu |
| Find the familiar and name it | done | 25 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | familiar-opening familiar-naming |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Offer a treat to the small green creature east of town. | town_before town_before-mark town_before-words |
| Befriend Mossling with a treat | done | 23 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | mossling |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | name_friend |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | dress-head dress-neck |
| Look through the satchel and use something | done | 3 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | satchel-tools satchel-key-items satchel-treats satchel-cosmetics satchel-materials satchel-used |
| Use every key once, and see their line go away | done: before: ESC PAUSE | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | keys-some-left keys-gone |
| Read about it in the Field Journal | done | 2 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | journal |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | two_fit |
| Get hurt and heal at the clinic | done | 36 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | heal-battle-cindervole heal-hurt heal-doctor |
| See the clinic and the sanctuary behind it | done | 17 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | clinic_room-room clinic_room-sanctuary clinic_room-shelter |
| Free the pool from its snags | done | 24 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 3 | Clear the choked pool in east Fernwood. Two gold eyes wait. | pool_before-choked pool_before-free |
| Befriend Brackenewt without a battle | done | 21 s | 0 | Ampust (Ampust) 6, Tuffet (Mossling) 3, Puddle (Brackenewt) 5 | Stand still with Pip in the ferns north of the pool. | brackenewt |
| Battle with own techniques, an Instinct and healing moves | done: used leaf_flick, pond_slap, wraith_pounce; Instincts dew_rest; 18 HP healed by moves | 195 s | 3 | Tuffet (Mossling) 4, Ampust (Ampust) 6, Puddle (Brackenewt) 6 | Stand still with Pip in the ferns north of the pool. | four_moves-battle-gloamoth four_moves-techniques four_moves-healing four_moves-battle-srmimilghel |
| Learn a move | done: 4 battles, Tuffet 4, Ampust 6, Puddle 6 to Tuffet 6, Ampust 7, Puddle 7 | 275 s | 4 | Tuffet (Mossling) 6, Ampust (Ampust) 7, Puddle (Brackenewt) 7 | Stand still with Pip in the ferns north of the pool. | learn_move-learned learn_move |
| Evolve a creature | done: 3 battles, Tuffet 6, Ampust 7, Puddle 7 to Tuffet 7, Ampust 8, Puddle 8 | 226 s | 3 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Stand still with Pip in the ferns north of the pool. | evolve-became finding-01 evolve-became evolve |
| Learn the glow in the ferns | done | 14 s | 0 | Tuffet (Mossbarrow) 7, Ampust (Ampust) 8, Puddle (Mirewarden) 8 | Talk to Corin Vale where the path leaves town to the east. | glow-watching glow-learned |
| Fill the party with six friends | done | 139 s | 3 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | full_party |
| Meet six kinds of creatures in battle or as friends | done: cindervole, ampust, gloamoth, mossling, srmimilghel, mossbarrow, mirewarden; affinities Fire, Ghost, Bug, Plant, Earth, Water | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | six_species |
| Walk on, and close the game without a word to it | done | 7 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | walk_on |
| Open it again: all of it is still there | done: 0 units and 0 s of the last walk are missing | 0 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | reopened |
| Sleep until the evening and walk about at night | done | 251 s | 0 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | night-bed night-evening night |
| Meet somebody in the rain | done: Mossling 4, won | 333 s | 1 | Tuffet (Mossbarrow) 8, Ampust (Ampust) 9, Puddle (Mirewarden) 9, Cindervole (Cindervole) 6, Srmimilghel (Srmimilghel) 6, Gloamoth (Gloamoth) 7 | Talk to Corin Vale where the path leaves town to the east. | rain |
| Beat Corin | done | 189 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | corin-mark corin-meeting corin-begins corin |
| Walk into the Hollow with the light | done | 5 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 10, Puddle (Mirewarden) 10, Kilnvole (Kilnvole) 8, Srmimilghel (Srmimilghel) 7, Gloamoth (Gloamoth) 8 | Let Pip light the way into the Hollow in the east. | hollow |
| Calm Antlermoth | done | 119 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | The roots have let go. Walk on to the far end of the Hollow. | antlermoth-meeting antlermoth-battle-antlermoth antlermoth-begins antlermoth |
| Decide for the town | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | decide-question decide-closing-brassleaf decide-closing-the-pool decide-closing-party decide-decided |
| Look at the town with the water | failed: the words do not fit: Field Journal: you have noted how Antlermoth lives. Mill keeper Stay in the doorway, please. Flour and rain do not go together. F  CONTINUE  | 19 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | town_after [town_after-words](web-again/town_after-words.png) town_after-failed |
| Look at the pool without the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | pool_after pool_after-words |
| Walk west to the farms | done | 24 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farms-signpost farms |
| Hear what the people there have to say | done | 65 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | farm_folk-farmer farm_folk-farmhand farm_folk-orchardist |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 |  | save-pause save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | [kept-world](web-again/kept-world.png) kept-party |
| Decide for the pool instead | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | decide_other-mark decide_other-question decide_other-closing-brassleaf decide_other-closing-the-pool decide_other-closing-party decide_other-decided |
| Look at the town without the water | done | 15 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | town_other town_other-words |
| Look at the pool with the water | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | pool_other pool_other-words |
| Walk west to the farms again | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_road |
| Hear both sides of the old path | done | 65 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_sides-mark through_sides-farmer through_sides-farmhand through_sides-orchardist |
| Look at the bank, the field and the bread stall as they are | done: behind the bank after 16 s | 103 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_before-bank through_before-field through_before-stall |
| Wait for dusk in the hay and watch the herd | done | 26 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_herd |
| Decide: Open it for the herd | done | 57 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_decide-question through_decide-decided |
| Watch the herd on the way that it goes now | done | 18 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_herd_after |
| Hear what the farms say to it | done | 53 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_people-farmer through_people-farmer through_people-farmer through_people-farmhand through_people-orchardist through_people-orchardist |
| Look at the bank, the field and the bread stall now | done: behind the bank after 2 s | 50 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_after-bank through_after-field through_after-stall |
| Hear what Brassleaf says to it | done | 58 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | through_town-elder through_town-elder through_town-elder through_town-elder through_town-elder through_town-elder through_town-child through_town-child through_town-porter through_town-porter through_town-porter through_town-porter through_town-porter |
| Battle Corin and his new friend | done: won, against Ringram 8, Gloamoth 8, Srmimilghel 8 | 253 s | 1 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | through_corin-meeting through_corin-battle-ringram through_corin-begins |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 |  | through_save-pause through_save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | kept_through-world kept_through-party |
| Walk west to the farms again | done | 16 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_road |
| Hear both sides of the old path | done | 65 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_sides-mark around_sides-farmer around_sides-farmhand around_sides-orchardist |
| Look at the bank, the field and the bread stall as they are | done: behind the bank after 16 s | 103 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_before-bank around_before-field around_before-stall |
| Wait for dusk in the hay and watch the herd | done | 26 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_herd |
| Decide: Lead the herd around | done | 56 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_decide-question around_decide-decided |
| Watch the herd on the way that it goes now | done | 18 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_herd_after |
| Hear what the farms say to it | done | 50 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_people-farmer around_people-farmer around_people-farmhand around_people-farmhand around_people-orchardist around_people-orchardist |
| Look at the bank, the field and the bread stall now | done: behind the bank after 18 s | 100 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_after-bank around_after-field around_after-stall |
| Hear what Brassleaf says to it | done | 60 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | around_town-elder around_town-elder around_town-elder around_town-elder around_town-elder around_town-elder around_town-child around_town-child around_town-child around_town-porter around_town-porter around_town-porter around_town-porter around_town-porter |
| Battle Corin and his new friend | done: won, against Levinback 8, Gloamoth 8, Srmimilghel 8 | 170 s | 1 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | around_corin-meeting around_corin-battle-levinback around_corin-begins |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 |  | around_save-pause around_save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 12, Ampust (Ampust) 12, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | kept_around-world kept_around-party |
| Walk west to the farms again | done | 23 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_road |
| Hear both sides of the old path | done | 66 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_sides-mark lane_sides-farmer lane_sides-farmhand lane_sides-orchardist |
| Look at the bank, the field and the bread stall as they are | done: behind the bank after 19 s | 106 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_before-bank lane_before-field lane_before-stall |
| Wait for dusk in the hay and watch the herd | done | 47 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_herd |
| Ask for a lane and work for it | done | 90 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_work-farmhand lane_work-orchardist lane_work-lane_stone lane_work-lane_stakes |
| Decide: Cut a lane between | done | 56 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_decide-question lane_decide-decided |
| Watch the herd on the way that it goes now | done | 18 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_herd_after |
| Hear what the farms say to it | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_people-farmer lane_people-farmer lane_people-farmhand lane_people-farmhand lane_people-orchardist lane_people-orchardist |
| Look at the bank, the field and the bread stall now | done: behind the bank after 2 s | 54 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_after-bank lane_after-field lane_after-stall |
| Hear what Brassleaf says to it | done | 52 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 11, Puddle (Mirewarden) 12, Kilnvole (Kilnvole) 9, Srmimilghel (Srmimilghel) 8, Gloamoth (Gloamoth) 9 | Keep still with Pip at the burrow east of the clinic. | lane_town-elder lane_town-elder lane_town-elder lane_town-elder lane_town-elder lane_town-elder lane_town-child lane_town-child lane_town-porter lane_town-porter lane_town-porter lane_town-porter lane_town-porter |
| Battle Corin and his new friend | done: won, against Galewit 8, Gloamoth 8, Srmimilghel 8 | 113 s | 1 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 12, Puddle (Mirewarden) 13, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | lane_corin-meeting lane_corin-battle-galewit lane_corin-begins |
| Save in the pause menu and leave | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 12, Puddle (Mirewarden) 13, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 |  | lane_save-pause lane_save-start-menu |
| After a restart all of it is still there | done | 1 s | 0 | Tuffet (Mossbarrow) 10, Ampust (Ampust) 12, Puddle (Mirewarden) 13, Kilnvole (Kilnvole) 10, Srmimilghel (Srmimilghel) 9, Gloamoth (Gloamoth) 10 | Keep still with Pip at the burrow east of the clinic. | kept_lane-world kept_lane-party |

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
| evolve | Gloamoth 7 | Tuffet 6: 40/40 | Puddle 8: 54/60 | 7 | 36 s | won |
| evolve | Srmimilghel 6 | Tuffet 6: 40/40 | Tuffet 7: 12/42 | 11 | 59 s | won |
| full_party | Cindervole 6 | Tuffet 7: 52/52 | Tuffet 7: 52/52 | 2 | 8 s | befriended |
| full_party | Srmimilghel 6 | Tuffet 7: 52/52 | Tuffet 7: 49/52 | 2 | 9 s | befriended |
| full_party | Gloamoth 7 | Tuffet 7: 49/52 | Tuffet 8: 9/54 | 7 | 36 s | befriended |
| rain | Mossling 4 | Tuffet 8: 54/54 | Tuffet 8: 53/54 | 2 | 14 s | won |
| corin | Gloamoth 6, Cindervole 5, Srmimilghel 6, Brackenewt 6 | Tuffet 8: 54/54 | Tuffet 10: 53/58 | 23 | 128 s | won |
| antlermoth | Antlermoth 13 | Tuffet 10: 58/58 | Puddle 12: 68/68 | 8 | 53 s | won |
| through_corin | Ringram 8, Gloamoth 8, Srmimilghel 8 | Tuffet 10: 58/58 | Tuffet 12: 50/62 | 37 | 210 s | won |
| around_corin | Levinback 8, Gloamoth 8, Srmimilghel 8 | Tuffet 10: 58/58 | Tuffet 12: 45/62 | 21 | 128 s | won |
| lane_corin | Galewit 8, Gloamoth 8, Srmimilghel 8 | Tuffet 10: 58/58 | Puddle 13: 64/70 | 15 | 85 s | won |

### Noticed by the player

- nothing showed that something here would answer (step evolve, at (1724.0, 292.0), picture)

### Engine errors and warnings

None.
