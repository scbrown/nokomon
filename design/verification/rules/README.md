# Rules: promised and kept

Every rule of [`VISION.md`](../../../VISION.md) and
[Making it](../../../docs/book/src/making/README.md), where the game does it
and which test holds it. Tests are in `tests/` and named without `test_` and `.gd`;
code is in `src/`. **Closed** marks a gap that was found and closed with this table,
**missing** a promise that the game does not keep yet. `test_rules_table.py` checks that
every file named here exists, but not that a line is true: whoever changes a rule changes
its line. Every line was last read against the game in December 2026, after the choice on the old path.

## Closed

| Before | Now | Test |
| --- | --- | --- |
| Brackenewt joined at the pool and nobody got EXP. | 170 for each of its levels, as for a battle won: all for the one who leads, half for the rest, saved together with the friend. [Picture](4-pool-experience.png) | `pool`, `route_balance` |
| USE on a treat, the compass or the whistle said `Used inventory hook`. | A treat names whom to offer it to and where, the compass points to the spring, the familiar hears the whistle. [Treat](1-treat.png), [compass](2-compass.png) | `item_use` |
| An item without a use had a dead button that said KEY ITEM, also for scrap and spores. | No button. [Picture](3-no-use.png) | `item_use` |
| Winning against the wild Mirewarden at the full pool ended in a script error. It had level 1 and stood there again at once. | Levels 8 to 10, one more after each victory, and it stays away for a while. | `water_decision` |
| A creature that takes no food refused it with an empty line. | It says so. [Picture](5-grown-newt-refuses-food.png) | `water_decision` |
| Treats could run out for good, and then nobody could be befriended by food any more. | The doctor gives one to a player who has none. [Picture](6-doctors-treat.png) | `clinic` |
| Ivy Snare called itself quick, but does not strike first. | "Creeping ivy". | `reach` |
| Bank the Fire did not say that it raises defense. | It does. | `reach` |
| The Brass Bell Collar "hung from a branch", but is found between roots. | "Lay between the roots". | `reach` |
| Ampust and Srmimilghel had no attachment points, so the first friend of every player wore nothing. | Both wear every cosmetic in battle, in the world and in the party screen, and not a pixel of their pictures has changed. [Battle](../four-promises/battle-1280.png), [sanctuary](../four-promises/sanctuary-1280.png), [party](../four-promises/party-1280.png) | `attachment_points`, `cosmetics` |
| Healing moves worked only in a battle. | A friend who has one tends a hurt member in the party screen, once until the party rests. [Picture](../four-promises/tending-3-done-1280.png) | `tending`, `party_screen`, `encounter_balance` |
| Only friends who stay in the sanctuary rested there. | The party rests on the straw among them. [Picture](../four-promises/resting-2-asleep-1280.png) | `clinic_inside` |
| The rules knew `OBSERVE`, but no creature used it. | Gloamoth comes to a player who stays still in the ferns, once the familiar glows. [Picture](../four-promises/observing-2-near-1280.png) | `moth_watch` |
| The design page said that a gamepad can only accept a suggested name. | The page tells of the board of letters. | `dialogue_box` |
| There was no time of day and no weather, so creatures behaved according to species and home only. | Days, nights and one shower a day. Some sleep, seek shelter, hunt nobody at night, or come only then or in the rain. [Pictures](../time-and-weather/README.md) | `time_and_weather`, `wild_creatures` |
| Nobody became closer or colder to the player, and there were no groups. | Four of them remember what the player did, and greet, bring something, ask for help, fall silent or go aside. [Pictures](../remembrance/README.md) | `remembrance` |
| There was no sound. | Every species has a call; blows, steps, places and menus are heard, and so are the rain and the night. [List](../sound/README.md) | `sound`, `sounds` |
| The glow was the only thing that the familiar could learn. | It also learns to dig, finds what is buried and opens the way to a den. [Pictures](../burrow/README.md) Then it learns to follow tracks, and one leads to a sleeping Kilnvole. [Pictures](../tracking/README.md) | `burrow`, `tracking` |
| A glowing familiar lit no circle in the sanctuary behind the clinic. | The same circle as in town, forest and farms. [Before](../web-speed/sanctuary-before.png), [after](../web-speed/sanctuary-after.png) | `time_and_weather` |
| Choices changed no routes, and the rival did not battle again. | What is decided about the old path opens or leads around the way through the bank and the field, for the herd as well as for the player. Corin then offers one more battle, with somebody whom the answer has brought. [Pictures](../old-path/README.md) | `old_path` |
| Only a battle told what hurts a creature. Eight kinds can be won without one, and their pages in the journal stayed open for a player who battles nobody. | A long walk with a friend in the party tells it, too. [Picture](../journal/travelled.png) | `field_journal` |

## Missing

The game does not do these. None is a part of the first playable prototype in
`VISION.md`, except where a line says so.

| Promise in `VISION.md` | What the game does |
| --- | --- |
| Creatures behave according to species, environment, weather and time. | Hours and rain change only some of those in Fernwood, Frazel in the icehouse and Drovewyrm. At the farms only the herd has its hour, which is dusk; whoever can be met there minds neither. |
| A creature definition refers to portraits and battle behavior. | It has a call and poses for battle, but the battle picture is the portrait, too, and all opponents choose by the same rules. |
| Rarity and habitat tags. | Both are in the data. The habitat only chooses the leaf that is pressed into a full page of the journal. Nothing reads the rarity. |
| Swimming, gliding, revealing spirits, moving obstacles and speaking with ancient creatures. | The familiar learns to glow, to dig and to follow tracks, and nothing else. |
| Cosmetics for the face, the back and the tail. | Head and neck only, as the vision asks for the beginning. |
| Desktop builds, a part of the prototype. | A program plays the whole story in all of them, in the one for Windows without a graphics card and without sound ([how that went](../play-through/windows.md)). No person has played that one yet. |

## `VISION.md`

| Rule | Where | Test |
| --- | --- | --- |
| World of 32 x 32 tiles, player 24 x 24, crisp pixels of one size | `world/world_art.gd`, `world/scenery/` | `world_pixel_size`, `world_scenery`, `player_animation` |
| Earthy palette, one hand | `art/pxl/palettes/` | `art_style`, `palettes` |
| About 1900, no robots or electronics | all art and words | by eye |
| Creatures and the familiar have given names, used in party, clinic, talk and battle | `data/creature_instance.gd`, `game/familiar.gd` | `party_screen`, `battle_screen`, `clinic_inside` |
| The species name stays visible | `ui/party/party_screen.gd` | `party_screen` |
| Creatures and the familiar can wear accessories, the owner's two as well | `data/attachment_points.gd` | `attachment_points`, `cosmetics` (**closed**) |
| Healing creatures are valuable between battles, too | `game/tending.gd`, `ui/party/party_screen.gd` | `tending`, `party_screen` (**closed**) |
| Rest at safe locations or sanctuaries | `world/features/clinic.gd` | `clinic`, `clinic_inside` (**closed**) |
| Recruitment by observation | `world/features/moth_watch.gd`, `world/behavior/drawn_behavior.gd` | `moth_watch` (**closed**) |
| Cosmetics change no statistic | `data/wearer.gd`; the engine never reads them | `cosmetics` |
| Creatures are seen in the world; some run, some come, some stalk and attack; an attack starts an encounter | `world/behavior/` | `creature_behavior`, `wild_creatures` |
| Some follow the hours and the rain; the story and the hints need nobody who is not always there | `game/world_clock.gd`, `data/spawns/` | `time_and_weather` (**closed**) |
| Befriending by food, by tiring first, by helping | `battle/engine/battle_state.gd`, `world/features/pool.gd` | `battle_engine`, `pool` |
| A creature that has come over and takes food at full health eats from the hand, without a battle | `world/features/hand_feeding.gd` | `hand_feeding` |
| Befriending by watching: Galewit joins whoever stands still by its nest | `world/features/nest_watch.gd`, `world/behavior/decoy_behavior.gd` | `farm_creatures` |
| Befriending by reading signs: Drovewyrm goes behind whoever walks ahead of it | `world/features/drove.gd`, `world/behavior/last_in_line_behavior.gd` | `drovewyrm` |
| Befriending by coming back, and a friend who stays where it lives: the Tarrier | `world/features/tarry.gd`, `world/behavior/tarry_behavior.gd` | `tarrier` |
| Befriending by helping: Hodmadross drinks a pond clear once there is a gap in the lime; if it goes along, the water turns again | `game/slag_water.gd`, `world/features/slag.gd`, `world/behavior/slow_drinker_behavior.gd` | `hodmadross` |
| Befriending by watching: Frazel joins whoever stands still in a cold room | `world/features/icehouse.gd`, `world/behavior/cold_behavior.gd` | `icehouse`, `icehouse_changes` |
| A soaked creature takes half as much again from Electric, and the battle says so | `battle/engine/battle_fighter.gd`, `battle/battle_text.gd` | `battle_engine` |
| Treats are used up, never heal, and befriending is no defeat | `battle/battle_screen.gd`, `battle/engine/battle_state.gd` | `battle_engine`, `battle_screen`, `save_continue` |
| The familiar goes along, takes no place, never battles | `game/familiar.gd`, `world/features/familiar.gd` | `game_session`, `familiar` |
| Adaptations are learned for good and never equipped: the glow, digging and tracking | `world/features/familiar.gd`, `world/features/burrow.gd`, `world/features/tracking.gd` | `familiar`, `burrow`, `tracking` |
| Creatures leave tracks where they really walk; age and rain wear them away | `game/track_log.gd`, `world/features/footprints.gd` | `tracking` |
| Each species has a call; places, blows and menus are heard | `audio/sound.gd`, `data/creatures/` | `sound` (**closed**) |
| Learning about creatures: a journal that fills by seeing, watching, battling, travelling together and befriending | `game/field_journal.gd`, `world/features/field_notes.gd` | `field_journal` |
| The page of every friend who can be won without a battle can be filled without one | `game/field_journal.gd` | `field_journal` (**closed**) |
| 14 affinities, the whole table, two affinities multiply | `data/affinities/`, `battle/battle_rules.gd` | `battle_rules` |
| Ampust is Ghost and Bug, Srmimilghel is Earth and lives in the clearing | `data/creatures/`, `data/spawns/` | `content`, `world_walks` |
| Up to six in the party, one active | `game/game_session.gd`, `battle/engine/battle_state.gd` | `game_session`, `battle_engine` |
| Name, level, HP and status of the opponent stay visible | `battle/battle_card.gd` | `battle_screen` |
| Mouse, keys, gamepad and touch in battle | `battle/battle_screen.gd` | `battle_screen` |
| Three techniques and one Instinct, which deals no damage; more are known than equipped | `data/creature_instance.gd` | `content`, `creature_instance` |
| Move, switch or withdraw; some techniques punish a switch | `battle/engine/battle_state.gd` | `battle_engine` |
| Wild battles are short, larger ones are for the rival | `data/encounters/`, `world/exploration_world.gd` | `encounters`, `reach` |
| EXP for defeating and for befriending | `progress/progress_rules.gd`, `main/main.gd` | `progress_rules`, `progress`, `pool` (**closed**) |
| 420 to 800 EXP for the first level, 250 more for each | `data/creature_instance.gd` | `creature_instance`, `content` |
| Evolution and new moves at levels set for each species | `data/creatures/` | `content`, `progress_rules` |
| No item heals; food heals nobody | `data/items/`: there is no such effect | `battle_engine` |
| Satchel: pockets left, list in the middle, details right with picture, words and action | `ui/inventory/inventory_screen.gd` | `satchel_art`, `item_use` (**closed**) |
| Content is data with stable IDs | `data/content_catalog.gd` | `content`, `content_export` |
| Desktop and browser builds, no threads | `export_presets.cfg` | `export_presets`, `content_export`; the builds with `smoke_build.py` |
| One settlement and clinic, one biome, at least six creatures, one rival, one guardian, one decision that changes town and pool | `world/features/` | `clinic`, `encounters`, `water_decision` |
| More to find that is no part of the story: the icehouse in the town | `world/features/icehouse.gd` | `icehouse`, `icehouse_changes` |
| A second region to explore, no part of the story: the farms | `world/features/farms.gd`, `world/scenery/farms_layout.gd` | `farms`, `farm_creatures` |

## The play-through and its proposals

| Rule | Where | Test |
| --- | --- | --- |
| Start in Brassleaf with Ampust, name the familiar, Wick is suggested | `main/main.gd`, `world/features/familiar.gd` | `familiar` |
| It answers only when faced and when nothing else wants the key | `world/features/familiar.gd` | `familiar` |
| Glow: 4 seconds still in the ferns; walking starts over, the satchel only holds it | `world/features/familiar.gd` | `familiar` |
| Corin: Gloamoth 6, Cindervole 5, Srmimilghel 6; against six also Brackenewt 6 | `data/encounters/corin_vale.tres` | `reach`, `encounters`, `route_balance` |
| The hints lead to friends, practice or rest until the party can win, by what it can do and not by a level | `game/readiness.gd`, `game/story_guide.gd` | `story_guide`, `readiness`, `route_balance` |
| Corin and the familiar say that they would wait, but hold up nobody with two fit creatures | `world/features/rival.gd`, `world/features/guardian.gd` | `encounters` |
| He only talks until two are fit, can be walked around, and does not ask for this battle after the water is decided | `world/features/rival.gd` | `encounters` |
| Once the old path is decided he offers one more battle: Ringram, Levinback or Galewit first, by the answer, and two more, all at level 8 | `data/encounters/`, `world/features/rival.gd` | `old_path`, `encounter_balance` |
| Antlermoth: level 13, Mystic and Bug, not befriended, stays in the Hollow | `data/encounters/hollow_guardian.tres`, `world/features/guardian.gd` | `reach`, `encounters` |
| Strikes until half its HP; then Lowered Crown: half the damage, none dealt, three times as hard after a blow; the intent shows it, the journal warns | `battle/engine/opponent_choice.gd`, `world/features/guardian.gd` | `encounters`, `battle_look` |
| It is never Poisoned | `data/traits/spring_fed.tres` | `reach` |
| Three creatures win about two times in three, two one in three, one never | `data/encounters/` | `encounter_balance` |
| The whole story can be played from start to end with keys | `tests/play/` | `story_player`; the builds with `play_story.py` |
| 60 to 90 minutes, about 7 wild battles before Corin, most of them against somebody new | `data/spawns/` | `route_balance` |
| Mossling 7, Lambcap 7, Cindervole 8, Brackenewt 8, Sparchin 8 evolve; the others do not | `data/creatures/` | `content` |

## Battle rules

| Rule | Where | Test |
| --- | --- | --- |
| No chance: the same choices give the same battle | `battle/engine/battle_state.gd` | `battle_engine_play` |
| The damage formula, at least 1 | `battle/battle_rules.gd` | `battle_rules`, `battle_engine` |
| Stages from -3 to +3, worth the same share for every technique, over when leaving the field | `battle/battle_rules.gd`, `battle/engine/battle_fighter.gd` | `battle_rules`, `battle_engine` |
| Withdraw, switch, then moves by priority and speed; the player on a tie | `battle/engine/battle_state.gd` | `battle_engine` |
| A switch uses the turn, a replacement after a faint does not | `battle/engine/battle_state.gd` | `battle_engine` |
| Whoever is sent in is fresh, and that makes a sensible switch worth its turn | `battle/battle_rules.gd` | `switching`, `switching_screen` |
| Withdrawing always works in the wild unless Rooted; never against rival or guardian | `battle/engine/battle_state.gd` | `battle_engine`, `encounters` |
| Losing costs only the walk; the party wakes healed at the clinic | `main/main.gd` | `clinic` |
| Food in a battle uses the turn, comes first, only in the wild | `battle/engine/battle_state.gd` | `battle_engine` |
| End of the turn: healing, then status, the player's side first; if both are down the player has lost | `battle/engine/battle_state.gd` | `battle_engine` |
| One status at a time; its turns count only on the field | `battle/engine/battle_fighter.gd` | `battle_engine` |
| The six statuses and their numbers, and which last after the battle | `data/statuses/` | `content`, `battle_engine`, `reach` |
| The intent shows the kind of move and is kept | `battle/engine/opponent_choice.gd` | `battle_engine`, `battle_look` |
| The opponent's choice: when it uses its Instinct, never twice in a row, three times at most, no recovery in the wild, else the most power, counting affinity and Soaked; only a rival calls somebody back, once | `battle/engine/opponent_choice.gd` | `battle_engine` |
| Every move is worth a turn against somebody, none is always the best | `data/moves/` | `move_balance` |

## Progress

| Rule | Where | Test |
| --- | --- | --- |
| 170 for each level, 1.5 times for the rival, 2 for the guardian | `progress/progress_rules.gd` | `progress_rules` |
| Fighters all, the rest half, fainted ones and the new friend none | `progress/progress_rules.gd` | `progress_rules`, `progress` |
| Without a battle the one who leads counts as a fighter | `main/main.gd` | `pool` (**closed**) |
| HP of a level is added; fainted stays fainted | `progress/progress_rules.gd` | `progress_rules` |
| A move without a free place asks; it can be changed at any time outside battle | `ui/progress/progress_screen.gd`, `ui/party/party_screen.gd` | `progress`, `party_screen` |
| Evolution can be declined and is offered again at the next level | `ui/progress/progress_screen.gd` | `progress` |
| Evolving keeps name, share of HP, EXP, moves and cosmetics, and learns the new form's moves | `progress/progress_rules.gd` | `progress_rules` |
| The first option changes nothing | `ui/progress/progress_screen.gd`, `world/features/sluice.gd` | `progress`, `water_decision` |
| Snags in one order, 2 seconds each, no battle | `world/features/pool.gd` | `pool` |
| The seventh friend goes to the sanctuary, rests there, and somebody fit stays in the party | `game/game_session.gd` | `game_session`, `party_screen` |
| Tending: a fit one with a healing move, one member, once until a rest; nobody who has fainted; saved | `game/tending.gd`, `save/save_data.gd` | `tending`, `save_store`, `party_screen` |
| Tending is no way around a rest before Corin or Antlermoth | `game/tending.gd` | `encounter_balance`, `route_balance` |
| Gloamoth by watching: only after the lesson and a walk, quick steps or a battle end the attempt, never for good; EXP as at the pool | `world/features/moth_watch.gd` | `moth_watch` |
| The first one leads; two members change places | `game/game_session.gd` | `game_session`, `party_screen` |
| A cosmetic has one wearer; the familiar has its own card; wild creatures wear nothing | `game/game_session.gd`, `ui/party/party_screen.gd` | `game_session`, `cosmetics`, `party_screen` |
| The party is explained once after the first battle that brings a friend | `main/main.gd` | `save_continue` |
| Four cosmetics are given or found | `world/features/keepsakes.gd` | `keepsakes`, `reach` |
| USE always answers; no button without a use | `game/item_use.gd` | `item_use` (**closed**) |
| Everything in the data can be reached and is described rightly | `data/` | `reach` (**closed**) |

## Clinic and sanctuary

| Rule | Where | Test |
| --- | --- | --- |
| Doors work by walking and by key | `world/features/clinic.gd` | `clinic_inside` |
| The doctor heals for free, two at a time in the nests | `world/features/clinic.gd` | `clinic`, `clinic_inside` |
| Resting on the straw in the sanctuary, in the hay at the farms and in the den is as good as the doctor | `world/features/clinic.gd`, `world/features/farms.gd`, `world/features/tunnel.gd` | `clinic_inside`, `farms`, `burrow` |
| The bed leads to the next morning or evening | `world/features/clinic.gd` | `time_and_weather` |
| The hour and the rain are seen in the sanctuary, and a familiar that glows lights it | `world/features/daylight.gd` | `time_and_weather` (**closed**) |
| One treat for a player who has none | `world/features/clinic.gd` | `clinic` (**closed**) |
| Friends walk about in what they wear, answer, and can be exchanged at the shelter | `world/interiors/clinic_inside.gd` | `clinic_inside`, `party_screen` |
| Waking beside a bed; a save from inside goes on at the door | `world/features/clinic.gd` | `clinic`, `clinic_inside` |
| Wild creatures rest meanwhile; the familiar comes along | `world/features/clinic.gd` | `clinic_inside` |

## Creatures in the world

| Rule | Where | Test |
| --- | --- | --- |
| Curious, wary and aggressive, with their times and distances | `world/behavior/` | `creature_behavior` |
| Each state has a sign | `world/behavior/creature_sign.gd` | `wild_creatures` |
| They stay at home, out of town and 400 away from the clinic; nobody is hunted there or for 8 seconds after an encounter | `world/behavior/wild_creatures.gd`, `world/exploration_world.gd` | `wild_creatures` |
| A friend is gone for good; others come back when the player is not near | `world/behavior/wild_creatures.gd`, `world/features/pool_water.gd` | `wild_creatures`, `water_decision` |
| `after` and `always_another`: somebody is always there | `data/spawns/` | `wild_creatures`, `content` |
| One level more after each victory, up to the highest | `world/exploration_world.gd` | `wild_creatures`, `water_decision` |

## Data, session and features

| Rule | Where | Test |
| --- | --- | --- |
| Folders are listed, IDs are file names, references exist | `data/content_catalog.gd` | `content`, `content_export` |
| All kinds of `MoveEffect` and trait hooks | `battle/engine/battle_state.gd` | `battle_engine` |
| Evolved creatures keep the trait of their first form | `data/creatures/` | `reach` |
| A new instance equips the latest moves; `equip` refuses an invalid set | `data/creature_instance.gd` | `creature_instance` |
| Save version 2, upgraded from 1; damaged saves are kept aside | `save/` | `save_store`, `save_continue` |
| The battle can be written down and read back | `battle/engine/battle_state.gd` | `battle_engine_play` |
| Nothing is saved during a battle | `game/game_session.gd` | `game_session`, `save_continue` |
| World facts are bool, int or String | `game/world_state.gd` | `creature_instance` |
| The sluice: closed by roots, names both costs, asks once more, is final | `world/features/sluice.gd` | `water_decision` |
| Town: mill, garden, lamps, one biscuit after each rest, not added up, and none once the barley has gone | `world/features/town_water.gd` | `water_decision`, `old_path` |
| The old path: both sides have to be heard and the herd seen, a third answer takes work, and each one changes the farms, the town, the people and the herd for good | `game/path_decision.gd`, `world/features/old_path.gd` | `old_path` |
| Pool: dry without Brackenewt, or full with a Mirewarden | `world/features/pool_water.gd` | `water_decision` (**closed**) |
| Features get the key first; nobody is shut in | `world/exploration_world.gd` | `world_features`, `world_walks` |
| New Game asks and keeps a backup; the pause menu opens only while the player can walk | `ui/start/`, `ui/pause/` | `menus` |
| Every step of the guide names an act and a place, in at most 62 letters; nothing that gives away either decision | `game/story_guide.gd` | `story_guide` |
| The hint shows for a while when it changes | `ui/notice/notice_line.gd` | `closing` |
| The closing scene is played once and thanks everybody by name | `world/features/closing.gd` | `closing` |
| An old save gets the familiar's default name | `world/features/familiar.gd` | `familiar` |
| Names of 1 to 12 letters by key, gamepad, mouse and touch | `ui/dialogue/dialogue_box.gd`, `ui/naming/` | `dialogue_box`, `naming_box` |
| Backdrop by place, hour and rain; every event has its effect; gentle light | `battle/battle_art.gd`, `battle/battle_backdrop.gd` | `battle_look`, `battle_effects`, `battle_hours` |
| A battle goes on at the reader's pace | `battle/battle_screen.gd` | `reader_pace` |
| The hour goes on only while the player may walk, and a save keeps it | `game/world_clock.gd` | `time_and_weather` |

## Map and art

| Rule | Where | Test |
| --- | --- | --- |
| Whoever would answer the key has a mark overhead, and each key is named until it was used once | `world/interact_mark.gd`, `ui/prompts/key_line.gd` | `seeing` |
| What stands in front of the player or a creature is see-through | `world/scenery/see_through.gd` | `seeing` |
| Every screen has a layout for an upright window | `view/upright.gd`, `battle/battle_layout.gd` | `upright` |
| Every place of the map can be walked to, the farms too | `world/scenery/scenery_layout.gd`, `world/scenery/farms_layout.gd` | `world_walks`, `farms` |
| A place recovers in one night; normal play never makes it uneasy | `game/habitats.gd` | `habitats` |
| Night is blue and never black; lamps, windows and a familiar that glows hold it back | `world/features/daylight.gd` | `time_and_weather` |
| The Hollow is closed until the familiar glows | `world/features/hollow_dark.gd` | `familiar` |
| Solid at the base; nothing solid in the home of a creature | `world/scenery/world_scenery.gd` | `world_scenery` |
| Sizes of creatures, evolved creatures and the guardian | `assets/gen/` | `pixel_creatures`, `evolved_creatures`, `guardian_art` |
| Outline, forest floor, shadows, no empty rows, cuts of neckwear for round creatures | `art/pxl/` | `art_style`, `attachment_points` |
| Whole pixels in every usual window: interface, world and battle view | `view/pixel_view.gd`, `world/world_camera.gd` | `view` |
| The owner's two sprites are not redrawn | `scripts/check_art_sources.sh` | `attachment_points` compares checksums |

The pictures are taken with

    godot --path . --resolution 1280x720 --script res://tests/tools/capture_rules.gd -- <folder>
