# The vision against the game, rule by rule

Every sentence of [VISION.md](../../VISION.md) that says how something works, and what the game
does. Read in December 2026 at commit `79b80bb4`, together with four open pull requests that
are counted as there and named: [#97](https://github.com/scbrown/nokomon/pull/97), [#98](https://github.com/scbrown/nokomon/pull/98), [#101](https://github.com/scbrown/nokomon/pull/101) and [#103](https://github.com/scbrown/nokomon/pull/103).

| Verdict | Meaning | Rules and lines |
| --- | --- | --- |
| **as written** | The game does it, and a test would fail if it stopped | 67 |
| **partly** | A part is missing, or no test holds it | 10 |
| **not there** | The game does not do it | 3 |
| **later** | Not a rule for the first version | 3 |

**In short:** all twelve lines of the first playable prototype are there; one of them lacks a person who has
played the Windows build. Of the mechanics, one is missing altogether: nobody *remembers* the player,
as communities or groups. One is there but does not
matter as the vision wants it: *switching*. The rest is small, waits in a pull request, or is a "may" in the vision.

How it was checked: the tests were read, not only their names. In the tables a test stands
after the code. The longer table, with the rules of [mechanics.md](mechanics.md), is in
[design/verification/rules](../../design/verification/rules/README.md).
A number such as **[3]** leads to the [list of what is not as written](#not-as-written).

## World and look

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| A few connected regions, no endless made-up map | as written | [exploration_world.gd](../../src/world/exploration_world.gd) · [farms_layout.gd](../../src/world/scenery/farms_layout.gd) | [world_walks](../../tests/test_world_walks.gd) · [farms](../../tests/test_farms.gd) |
| Creatures are seen where they live | as written | [wild_creatures.gd](../../src/world/behavior/wild_creatures.gd) | [wild_creatures](../../tests/test_wild_creatures.gd) |
| They behave by species, place, weather and hour | partly **[5]**: some sleep, take shelter or come only at night or in the rain; most at the farms mind neither | [spawn_definition.gd](../../src/data/spawn_definition.gd) | [time_and_weather](../../tests/test_time_and_weather.gd) |
| Pixel art with crisp edges and one pixel size, tiles of 32 x 32, a player of 24 x 24 | as written | [pixel_view.gd](../../src/view/pixel_view.gd) | [view](../../tests/test_view.gd) · [world_pixel_size](../../tests/test_world_pixel_size.gd) · [player_animation](../../tests/test_player_animation.gd) · [guardian_art](../../tests/test_guardian_art.gd) |
| Earthy colors, layered dark greens in the forest, warm towns | partly **[14]**: tests hold the palette, only eyes can judge the mood | [palettes/](../../art/pxl/palettes/) | [palettes](../../tests/test_palettes.py) · [art_style](../../tests/test_art_style.gd) |
| About 1900: steam, mills, rails, no robots and no electronics; quick movement, clean outlines, clear poses | partly **[14]**: outlines, steps and poses have tests, the rest is by eye | [gen/](../../assets/gen/) | [art_style](../../tests/test_art_style.gd) · [battle_poses](../../tests/test_battle_poses.gd) · [player_animation](../../tests/test_player_animation.gd) |

## Bonds and choices

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Creatures and the familiar have given names, used in party, clinic, talk and battle | as written | [creature_instance.gd](../../src/data/creature_instance.gd) · [naming/](../../src/ui/naming/) | [party_screen](../../tests/test_party_screen.gd) · [clinic_inside](../../tests/test_clinic_inside.gd) · [battle_screen](../../tests/test_battle_screen.gd) · [familiar](../../tests/test_familiar.gd) |
| The species name stays visible where one looks things up | as written | [party_card.gd](../../src/ui/party/party_card.gd) · [journal_screen.gd](../../src/ui/journal/journal_screen.gd) | [party_screen](../../tests/test_party_screen.gd) · [field_journal](../../tests/test_field_journal.gd) |
| Both wear hats, ribbons, scarves, flowers, glasses, badges and collars, for looks only | as written | [wearer.gd](../../src/data/wearer.gd) | [cosmetics](../../tests/test_cosmetics.gd) · [satchel_art](../../tests/test_satchel_art.gd) |
| Cosmetics follow points on head and neck in every frame, without a picture for each pair | as written | [attachment_points.gd](../../src/data/attachment_points.gd) | [attachment_points](../../tests/test_attachment_points.gd) · [cosmetics](../../tests/test_cosmetics.gd) |
| Points for face, back and tail | later | | |
| Human needs are real, kindness to creatures costs something, no meter of good and evil | as written | [water_decision.gd](../../src/game/water_decision.gd) · [path_decision.gd](../../src/game/path_decision.gd) | [water_decision](../../tests/test_water_decision.gd) · [old_path](../../tests/test_old_path.gd) |
| Choices change settlements and their services | as written | [town_water.gd](../../src/world/features/town_water.gd) | [water_decision](../../tests/test_water_decision.gd) · [old_path](../../tests/test_old_path.gd) |
| They change habitats and how many live there | as written | [habitats.gd](../../src/game/habitats.gd) | [habitats](../../tests/test_habitats.gd) · [water_decision](../../tests/test_water_decision.gd) |
| They change migration, routes, talk and later battles | as written | [old_path.gd](../../src/world/features/old_path.gd) | [old_path](../../tests/test_old_path.gd) |
| They change relationships with communities and groups that protect nature | not there **[1]** | | |
| They change how the familiar behaves and understands the world | partly **[4]**: it reacts in one line of text after each decision, then does as before | [sluice.gd](../../src/world/features/sluice.gd) | [old_path](../../tests/test_old_path.gd) |
| Examples of dilemmas: a migration route, water for town or pool, a dangerous guardian | partly **[13]**: the first two are there, the guardian is no decision of its own | [decisions/](../../src/data/decisions/) | [old_path](../../tests/test_old_path.gd) · [water_decision](../../tests/test_water_decision.gd) |

## Exploring and befriending

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Some run away, some come, some stalk and attack; an attack starts an encounter | as written | [behavior/](../../src/world/behavior/) | [creature_behavior](../../tests/test_creature_behavior.gd) · [wild_creatures](../../tests/test_wild_creatures.gd) |
| Befriending by battle, or by watching, helping, feeding or answering its habits | as written | [recruitment/](../../src/data/recruitment/) | [moth_watch](../../tests/test_moth_watch.gd) · [pool](../../tests/test_pool.gd) · [hand_feeding](../../tests/test_hand_feeding.gd) · [drovewyrm](../../tests/test_drovewyrm.gd) · [hodmadross](../../tests/test_hodmadross.gd) |
| Treats come out of the satchel and are used up | as written | [battle_screen.gd](../../src/battle/battle_screen.gd) | [battle_screen](../../tests/test_battle_screen.gd) · [hand_feeding](../../tests/test_hand_feeding.gd) |
| Food does not win everybody; the wary and the aggressive have to be calmed first | as written | [battle_state.gd](../../src/battle/engine/battle_state.gd) | [battle_engine](../../tests/test_battle_engine.gd) |
| Treats never restore HP, and a friend does not count as beaten | as written | [battle_state.gd](../../src/battle/engine/battle_state.gd) | [battle_engine](../../tests/test_battle_engine.gd) |
| Rare creatures are memorable to find, not a matter of luck | as written | [drove.gd](../../src/world/features/drove.gd) · [slag.gd](../../src/world/features/slag.gd) | [drovewyrm](../../tests/test_drovewyrm.gd) · [hodmadross](../../tests/test_hodmadross.gd) |
| The loop of seven steps, from the town and back to it | as written | [story_guide.gd](../../src/game/story_guide.gd) | [gamepad_story](../../tests/test_gamepad_story.gd) |

## The familiar

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Has a name, goes along, takes no place in the party, never battles | as written | [familiar.gd](../../src/game/familiar.gd) | [familiar](../../tests/test_familiar.gd) · [game_session](../../tests/test_game_session.gd) |
| What it has learned stays, and is never equipped | as written | [adaptations/](../../src/data/adaptations/) | [familiar](../../tests/test_familiar.gd) · [burrow](../../tests/test_burrow.gd) · [tracking](../../tests/test_tracking.gd) · [swimming](../../tests/test_swimming.gd) · [gliding](../../tests/test_gliding.gd) |
| One can see what it has learned | as written | [familiar.gd](../../src/world/features/familiar.gd) | [familiar](../../tests/test_familiar.gd) · [familiar_sprites](../../tests/test_familiar_sprites.gd) |
| Lights dark places | as written | [hollow_dark.gd](../../src/world/features/hollow_dark.gd) | [familiar](../../tests/test_familiar.gd) |
| Digs into tunnels and turns up buried things | as written | [burrow.gd](../../src/world/features/burrow.gd) | [burrow](../../tests/test_burrow.gd) |
| Follows creatures by scent and signs | as written | [tracking.gd](../../src/world/features/tracking.gd) | [tracking](../../tests/test_tracking.gd) |
| Swims through deep water | as written | [pond.gd](../../src/world/features/pond.gd) | [swimming](../../tests/test_swimming.gd) |
| Glides across gaps | as written | [gap_feature.gd](../../src/world/gap_feature.gd) | [gliding](../../tests/test_gliding.gd) |
| Moves natural obstacles | as written, in [#97](https://github.com/scbrown/nokomon/pull/97) **[2]** | `heavy_feature.gd` | `test_moving` |
| Reveals spirits and hidden paths | as written, in [#103](https://github.com/scbrown/nokomon/pull/103) **[2]** | `spirits.gd`, `fen.gd` | `test_spirits`, `test_fen` |
| Speaks with ancient creatures | as written, in [#101](https://github.com/scbrown/nokomon/pull/101) **[2]** | `listening.gd` | `test_listening` |
| What it becomes *may* make people ask where creatures end | not there **[12]**: nobody says a word about it | | |

## Affinities

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| The whole table: 2x, half, both at once, else neutral | as written; also compared with the table in the vision, line by line | [affinities/](../../src/data/affinities/) · [battle_rules.gd](../../src/battle/battle_rules.gd) | [battle_rules](../../tests/test_battle_rules.gd) |
| 14 affinities, Nature is called Plant | as written | [affinities/](../../src/data/affinities/) | [battle_rules](../../tests/test_battle_rules.gd) |
| New ones need no new battle code; a creature may have two | as written | [battle_rules.gd](../../src/battle/battle_rules.gd) | [battle_rules](../../tests/test_battle_rules.gd) · [workbench](../../tests/test_workbench.gd) |
| An advantage matters, but does not decide a battle alone | as written, **test new**: the better affinity wins about four of five duels at the same level | [battle_rules.gd](../../src/battle/battle_rules.gd) | [encounter_balance](../../tests/test_encounter_balance.gd) |
| Ampust is Ghost and Bug, Srmimilghel is Earth and lives in its clearing; the owner's pictures stay as they are | as written, **test new** | [creatures/](../../src/data/creatures/) | [content](../../tests/test_content.gd) · [world_scenery](../../tests/test_world_scenery.gd) · [attachment_points](../../tests/test_attachment_points.gd) |

Thirteen of the fourteen affinities have a creature. The first of Beast is in [#98](https://github.com/scbrown/nokomon/pull/98) **[3]**.

## Battles

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Turns only; statistics, moves, affinities, statuses and choices decide, never dodging | as written | [battle_state.gd](../../src/battle/engine/battle_state.gd) | [battle_engine](../../tests/test_battle_engine.gd) · [battle_engine_play](../../tests/test_battle_engine_play.gd) |
| Up to six in the party, one on the field; the player sends one out | as written; the first in the party goes, and the player sets that order before | [game_session.gd](../../src/game/game_session.gd) | [game_session](../../tests/test_game_session.gd) · [battle_engine](../../tests/test_battle_engine.gd) |
| Name, level, HP and status of the opponent stay visible | as written, **test of the level new** | [battle_card.gd](../../src/battle/battle_card.gd) | [battle_screen](../../tests/test_battle_screen.gd) |
| Large commands for mouse, controller and touch; green, mint, teal and cream | as written | [battle_button.gd](../../src/battle/battle_button.gd) · [battle_layout.gd](../../src/battle/battle_layout.gd) | [battle_screen](../../tests/test_battle_screen.gd) · [battle_ui_art](../../tests/test_battle_ui_art.gd) · [upright](../../tests/test_upright.gd) |
| Three techniques and one Instinct that does no damage; several Instincts are known, one is equipped | as written | [creature_instance.gd](../../src/data/creature_instance.gd) | [creature_instance](../../tests/test_creature_instance.gd) · [content](../../tests/test_content.gd) |
| Instincts protect, change statistics, heal, cleanse, prepare a counter | as written | [move_effect.gd](../../src/data/move_effect.gd) | [battle_engine](../../tests/test_battle_engine.gd) · [content](../../tests/test_content.gd) |
| Instincts *may* change priority or help a later switch | not there **[8]** | | |
| A turn is a move, a switch or withdrawing where that is allowed; priority, then speed | as written | [battle_state.gd](../../src/battle/engine/battle_state.gd) | [battle_engine](../../tests/test_battle_engine.gd) |
| Switching matters | partly **[6]**: possible and shown, but by simulation it does not win more battles | [battle_state.gd](../../src/battle/engine/battle_state.gd) | [battle_engine](../../tests/test_battle_engine.gd) |
| Some techniques punish a switch | partly **[7]**: the opponent's do; those of the player never can, because no opponent ever switches | [opponent_choice.gd](../../src/battle/engine/opponent_choice.gd) | [battle_engine](../../tests/test_battle_engine.gd) |
| Wild battles have fewer than six opponents, large ones are for the rival and the story | as written, **test new**: wild ones are alone, Corin has three, or four against six | [encounters/](../../src/data/encounters/) | [battle_screen](../../tests/test_battle_screen.gd) · [reach](../../tests/test_reach.gd) · [encounters](../../tests/test_encounters.gd) |

## Experience and recovery

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| EXP for beating and for befriending | as written | [progress_rules.gd](../../src/progress/progress_rules.gd) | [progress_rules](../../tests/test_progress_rules.gd) · [progress](../../tests/test_progress.gd) · [pool](../../tests/test_pool.gd) |
| 420 to 800 for the first level, by species, then 250 more each time | as written | [creature_instance.gd](../../src/data/creature_instance.gd) | [creature_instance](../../tests/test_creature_instance.gd) · [content](../../tests/test_content.gd) |
| Evolution and new moves at levels that each species sets in its data | as written | [creatures/](../../src/data/creatures/) | [content](../../tests/test_content.gd) · [progress](../../tests/test_progress.gd) |
| No potions, no item heals | as written, **test new** | [item_use.gd](../../src/game/item_use.gd) | [item_use](../../tests/test_item_use.gd) · [battle_engine](../../tests/test_battle_engine.gd) |
| Moves heal, protect and cleanse, in battle and between battles | as written | [tending.gd](../../src/game/tending.gd) | [tending](../../tests/test_tending.gd) · [battle_engine](../../tests/test_battle_engine.gd) · [move_balance](../../tests/test_move_balance.gd) |
| Doctors heal in town; rest heals in safe places | as written | [clinic.gd](../../src/world/features/clinic.gd) | [clinic](../../tests/test_clinic.gd) · [clinic_inside](../../tests/test_clinic_inside.gd) · [farms](../../tests/test_farms.gd) · [burrow](../../tests/test_burrow.gd) |
| Ways are made for this, not for a bag of potions | as written, by simulation | [readiness.gd](../../src/game/readiness.gd) | [route_balance](../../tests/test_route_balance.gd) · [encounter_balance](../../tests/test_encounter_balance.gd) |

## Satchel

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| A slim choice of pockets left, the list in the middle, picture, words and action right | as written, **test new**; in an upright window they stand one below the other | [inventory_screen.gd](../../src/ui/inventory/inventory_screen.gd) | [satchel_art](../../tests/test_satchel_art.gd) · [item_use](../../tests/test_item_use.gd) |
| Pockets for tools, key items, treats, cosmetics and materials | as written | [inventory_item_definition.gd](../../src/data/inventory_item_definition.gd) | [inventory_model](../../tests/test_inventory_model.gd) · [satchel_art](../../tests/test_satchel_art.gd) |
| Brass, iron, leather, parchment; clarity first | partly **[14]**: tests hold palette and size, the rest is by eye | [gen/](../../assets/gen/) | [satchel_art](../../tests/test_satchel_art.gd) |

## Story

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Railway, mill and farms close the old ways; the player meets those who try to understand them | as written, in a small part | [rival.gd](../../src/world/features/rival.gd) · [farm_folk.gd](../../src/world/features/farm_folk.gd) | [encounters](../../tests/test_encounters.gd) · [old_path](../../tests/test_old_path.gd) |
| No answer is obviously the perfect one | as written | [path_decision.gd](../../src/game/path_decision.gd) | [old_path](../../tests/test_old_path.gd) · [encounter_balance](../../tests/test_encounter_balance.gd) |
| Different *communities* want to preserve, adapt, move, manage, exploit or control | later: single people speak for a side; whole communities need more settlements | | |

## Technical direction

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Godot 4, GDScript, Compatibility renderer, web builds from the start | as written, **test of the renderer new** | [project.godot](../../project.godot) · [export_presets.cfg](../../export_presets.cfg) | [export_presets](../../tests/test_export_presets.gd) · [content_export](../../tests/test_content_export.gd) |
| Rules of battle without chance, apart from screens, animation and the save | as written | [engine/](../../src/battle/engine/) | [battle_engine_play](../../tests/test_battle_engine_play.gd) |
| A new creature needs data and pictures, no code | as written | [new-creature.md](../../docs/design/new-creature.md) · [workbench/](../../workbench/) | [workbench](../../tests/test_workbench.gd) · [content](../../tests/test_content.gd) |
| A creature's data names what the vision lists | partly: nothing reads the rarity **[11]**, the battle picture is also the portrait **[10]**, and there is no battle behavior of its own **[9]** | [creature_definition.gd](../../src/data/creature_definition.gd) | [content](../../tests/test_content.gd) |
| Affinities, moves, traits, statuses, recruitment and adaptations are data, too | as written | [content_catalog.gd](../../src/data/content_catalog.gd) | [content](../../tests/test_content.gd) |
| An editor tool for creatures | later, but there already | [workbench/](../../workbench/) | [workbench](../../tests/test_workbench.gd) |

## First playable prototype

| Line | Verdict | Test |
| --- | --- | --- |
| One settlement with a working clinic | as written: Brassleaf | [clinic](../../tests/test_clinic.gd) · [clinic_inside](../../tests/test_clinic_inside.gd) |
| One nearby biome | as written: Fernwood | [world_scenery](../../tests/test_world_scenery.gd) · [world_walks](../../tests/test_world_walks.gd) |
| About six creatures for battle | as written: 18 | [content](../../tests/test_content.gd) · [reach](../../tests/test_reach.gd) |
| A part of the affinities | as written: 13 of 14 | [battle_rules](../../tests/test_battle_rules.gd) · [content](../../tests/test_content.gd) |
| A party of up to six, one active | as written | [game_session](../../tests/test_game_session.gd) · [battle_engine](../../tests/test_battle_engine.gd) |
| Four moves, with Instincts and healing by creatures | as written | [content](../../tests/test_content.gd) · [battle_engine](../../tests/test_battle_engine.gd) |
| One friend without a battle that means something | as written: Brackenewt at the choked pool | [pool](../../tests/test_pool.gd) |
| The named familiar and one lasting adaptation | as written: the glow | [familiar](../../tests/test_familiar.gd) |
| Names, and a few cosmetics for head or neck | as written: ten | [party_screen](../../tests/test_party_screen.gd) · [cosmetics](../../tests/test_cosmetics.gd) |
| One rival and one guardian | as written: Corin and Antlermoth | [encounters](../../tests/test_encounters.gd) |
| One decision that changes town and nature visibly | as written: the spring | [water_decision](../../tests/test_water_decision.gd) |
| Desktop and browser builds | partly **[15]**: programs have played all of them, no person the one for Windows | [export_presets](../../tests/test_export_presets.gd) · [content_export](../../tests/test_content_export.gd) |

The question behind it, whether all this is a *satisfying* loop, no test can answer **[15]**.

## Not as written

**Small** is some data or one test, **medium** one pull request, **large** several.

| | What | Size | Proposal |
| --- | --- | --- | --- |
| 1 | No relationships with communities or groups | large | The only missing mechanic. Ask the owner first whether it belongs to the first version. If so: begin with the two sides at the farms, who greet, help or avoid the player by what was decided, in words and deeds and without a number |
| 2 | Obstacles, spirits and ancient creatures are not in the main line yet | small | Merge them one after the other. Each is clean against main, but [#103](https://github.com/scbrown/nokomon/pull/103) holds an earlier state of [#97](https://github.com/scbrown/nokomon/pull/97), and the three conflict with each other, so the second and the third have to be joined with main again |
| 3 | No creature of Beast in the main line | small | Bring [#98](https://github.com/scbrown/nokomon/pull/98) up to date, it conflicts now, and merge it |
| 4 | The familiar only has words for a decision | medium | One lasting habit for each answer: it drinks at the new stream, or lies down by the full pool |
| 5 | Hour and rain mean nothing to most creatures at the farms | medium | One habit for each species there; the data has the fields, places of shelter are missing |
| 6 | Switching is hardly worth it. The same 400 battles for each party size, once with a player who switches to a better affinity and once with one who never does by choice: with three against Corin 64 % and 67 % are won, against Antlermoth 65 % and 68 %; other sizes differ as little. The simulated player is simple, so a person may do better | medium | Make a switch pay, for example by letting whoever comes in take less from the first blow, measure again, and let a test hold it |
| 7 | No opponent ever switches, so four techniques promise something that cannot happen | medium | Corin may switch once when he is badly matched, and the shown intent says so. This changes the balance |
| 8 | No Instinct for priority or for a later switch | medium | A "may" in the vision. Two new effects and one Instinct for each, together with 7 |
| 9 | All species choose their moves by the same rules | medium | Two or three tempers in the data, such as careful and fierce |
| 10 | No portrait of its own | small | Let the owner say whether the battle picture is enough. It serves as the portrait everywhere now |
| 11 | Nothing reads the rarity, and the habitat only picks the leaf on a page of the journal | small | Show the rarity in words in the Field Journal, or take it out |
| 12 | Nobody wonders what the familiar is becoming | small | A "may". A line from two or three people once it has learned three things |
| 13 | The dangerous guardian is no dilemma | large | An example, not a rule. Keep it for the next region |
| 14 | Look, time and mood are judged by eye only | small | The owner looks once at pictures of all places and says yes or no |
| 15 | No person has played the Windows build, and no stranger the whole story | small | One evening with one or two people and a list of questions |

## More than the vision, or something else

These are proposals for the owner, who alone changes VISION.md. Each is in the game now.

**It answers an open question of the vision**

- *Enemy intent:* the game shows the kind of the next move, strike, guard, hinder or recover, and keeps to it.
- *Expeditions without potions:* 60 to 90 minutes and about seven wild battles before Corin, by simulation only.
- *Consequences:* a decision has its own page in the Field Journal, and a saved fact that everything reads.
- *The familiar's origin* stays open. It is found in the firebox of a cold locomotive, and Wick is the suggested name.

**Battles**

- Nothing is left to chance: no misses, no critical hits. The vision only asks for rules that can be repeated.
- Six statuses, stages from -3 to +3 and traits.
- Corin can be battled a second time after the old path, with somebody whom the answer has brought.

**World**

- More places: the farms as a second region, the icehouse, the ice pond and the den. [#103](https://github.com/scbrown/nokomon/pull/103) adds a fen.
- 18 creatures instead of about six.
- A second great decision, the old path, with a third answer that takes work.
- Day, night and rain with a clock, and people who go home in the evening.
- Habitats that get wary when many are beaten, and recover in one night.

**Bonds**

- The Field Journal, which fills by seeing, watching, battling, travelling and befriending.
- Tending: a friend with a healing move helps another one between battles.
- Feeding from the hand, and a milliner who makes cosmetics from things that were found.

**Around it**

- Sound, calls and a spoken narration, about which the vision says nothing but "sounds".
- Upright windows, touch controls, and a choice for less shaking and flashing.
- A workbench for new creatures, which the vision expects later.
- The game is for adults. The vision does not say so yet.

## Left out on purpose

Multiplayer, trading, more regions and creatures than the prototype needs, Shadow and Void, and other
later affinities such as Light, Storm, Dream or Sound. Nothing in the game hints at them, and the rules of
battle could carry turn-based play between two people without a rewrite.
