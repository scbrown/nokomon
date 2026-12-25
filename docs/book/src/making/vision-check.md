# The vision against the game, rule by rule

Every sentence of [VISION.md](../../../../VISION.md) that says how something works, and what the game
does. Read in December 2026 at commit `79b80bb4` together with four branches that are in the main line since
[#104](https://github.com/scbrown/nokomon/pull/104). Checked again at commit `1e7164c9`, by somebody who had not
built it: the story was played from a new game to the save at the end, and every line was looked for in the
code and the data before this page was read. Where this page said more than was found, it says so now.

| Verdict | Meaning | Rules and lines |
| --- | --- | --- |
| **as written** | The game does it, and a test would fail if it stopped | 76 |
| **partly** | A part is missing, or no test holds it | 6 |
| **not there** | The game does not do it | 0 |
| **later** | Not a rule for the first version | 2 |

**In short:** all twelve lines of the first playable prototype are there; one of them lacks a person who has
played the Windows build. Of the mechanics none is missing; the data of a creature does not name the points where cosmetics sit **[16]**. The rest is small, or is a "may" in the vision.

How it was checked: the tests were read, not only their names. In the tables a test stands
after the code. The longer table, with the rules of [Making it](README.md), is in
[design/verification/rules](../../../../design/verification/rules/README.md).
A number such as **[3]** leads to the [list of what is not as written](#not-as-written).

## World and look

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| A few connected regions, no endless made-up map | as written, and small: one map whose parts are the town, Fernwood, the farms, the ice pond, the fen and the Hollow, with rooms to go into | [exploration_world.gd](../../../../src/world/exploration_world.gd) · [farms_layout.gd](../../../../src/world/scenery/farms_layout.gd) | [world_walks](../../../../tests/test_world_walks.gd) · [farms](../../../../tests/test_farms.gd) |
| Creatures are seen where they live | as written | [wild_creatures.gd](../../../../src/world/behavior/wild_creatures.gd) | [wild_creatures](../../../../tests/test_wild_creatures.gd) |
| They behave by species, place, weather and hour | as written | [spawn_definition.gd](../../../../src/data/spawn_definition.gd) | [time_and_weather](../../../../tests/test_time_and_weather.gd) · [farm_hours](../../../../tests/test_farm_hours.gd) |
| Pixel art with crisp edges and one pixel size, tiles of 32 x 32, a player of 24 x 24 | as written | [pixel_view.gd](../../../../src/view/pixel_view.gd) | [view](../../../../tests/test_view.gd) · [world_pixel_size](../../../../tests/test_world_pixel_size.gd) · [player_animation](../../../../tests/test_player_animation.gd) · [guardian_art](../../../../tests/test_guardian_art.gd) |
| Earthy colors, layered dark greens in the forest, warm towns | partly **[14]**: tests hold the palette, only eyes can judge the mood | [palettes/](../../../../art/pxl/palettes/) | [palettes](../../../../tests/test_palettes.py) · [art_style](../../../../tests/test_art_style.gd) |
| About 1900: steam, mills, rails, no robots and no electronics; quick movement, clean outlines, clear poses | partly **[14]**: outlines, steps and poses have tests, the rest is by eye | [gen/](../../../../assets/gen/) | [art_style](../../../../tests/test_art_style.gd) · [battle_poses](../../../../tests/test_battle_poses.gd) · [player_animation](../../../../tests/test_player_animation.gd) |

## Bonds and choices

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Creatures and the familiar have given names, used in party, clinic, talk and battle | as written | [creature_instance.gd](../../../../src/data/creature_instance.gd) · [naming/](../../../../src/ui/naming/) | [party_screen](../../../../tests/test_party_screen.gd) · [clinic_inside](../../../../tests/test_clinic_inside.gd) · [battle_screen](../../../../tests/test_battle_screen.gd) · [familiar](../../../../tests/test_familiar.gd) |
| The species name stays visible where one looks things up | as written | [party_card.gd](../../../../src/ui/party/party_card.gd) · [journal_screen.gd](../../../../src/ui/journal/journal_screen.gd) | [party_screen](../../../../tests/test_party_screen.gd) · [field_journal](../../../../tests/test_field_journal.gd) |
| Both wear hats, ribbons, scarves, flowers, glasses, badges and collars, for looks only | as written | [wearer.gd](../../../../src/data/wearer.gd) | [cosmetics](../../../../tests/test_cosmetics.gd) · [satchel_art](../../../../tests/test_satchel_art.gd) |
| Cosmetics follow points on head and neck in every frame, without a picture for each pair | as written | [attachment_points.gd](../../../../src/data/attachment_points.gd) | [attachment_points](../../../../tests/test_attachment_points.gd) · [cosmetics](../../../../tests/test_cosmetics.gd) |
| Points for face, back and tail | later | | |
| Human needs are real, kindness to creatures costs something, no meter of good and evil | as written | [water_decision.gd](../../../../src/game/water_decision.gd) · [path_decision.gd](../../../../src/game/path_decision.gd) · [hollow_decision.gd](../../../../src/game/hollow_decision.gd) | [water_decision](../../../../tests/test_water_decision.gd) · [old_path](../../../../tests/test_old_path.gd) |
| Choices change settlements and their services | as written | [town_water.gd](../../../../src/world/features/town_water.gd) | [water_decision](../../../../tests/test_water_decision.gd) · [old_path](../../../../tests/test_old_path.gd) |
| They change habitats and how many live there | as written | [habitats.gd](../../../../src/game/habitats.gd) | [habitats](../../../../tests/test_habitats.gd) · [water_decision](../../../../tests/test_water_decision.gd) |
| They change migration, routes, talk and later battles | as written | [old_path.gd](../../../../src/world/features/old_path.gd) | [old_path](../../../../tests/test_old_path.gd) |
| They change relationships with communities and groups that protect nature | as written, **test new**: four groups, in words and deeds | [remembrance.gd](../../../../src/game/remembrance.gd) · [remembrance.gd](../../../../src/world/features/remembrance.gd) | [remembrance](../../../../tests/test_remembrance.gd) |
| They change how the familiar behaves and understands the world | as written | [familiar_habits.gd](../../../../src/game/familiar_habits.gd) | [habits](../../../../tests/test_habits.gd) |
| Examples of dilemmas: a migration route, water for town or pool, a dangerous guardian | as written, **test new**: the caps that Antlermoth guards, see [The caps that Antlermoth guards](hollow-caps.md) | [decisions/](../../../../src/data/decisions/) · [hollow_decision.gd](../../../../src/game/hollow_decision.gd) | [old_path](../../../../tests/test_old_path.gd) · [water_decision](../../../../tests/test_water_decision.gd) · [hollow_decision](../../../../tests/test_hollow_decision.gd) |

## Exploring and befriending

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Some run away, some come, some stalk and attack; an attack starts an encounter | as written | [behavior/](../../../../src/world/behavior/) | [creature_behavior](../../../../tests/test_creature_behavior.gd) · [wild_creatures](../../../../tests/test_wild_creatures.gd) |
| Befriending by battle, or by watching, helping, feeding or answering its habits | as written | [recruitment/](../../../../src/data/recruitment/) | [moth_watch](../../../../tests/test_moth_watch.gd) · [pool](../../../../tests/test_pool.gd) · [hand_feeding](../../../../tests/test_hand_feeding.gd) · [drovewyrm](../../../../tests/test_drovewyrm.gd) · [hodmadross](../../../../tests/test_hodmadross.gd) |
| Treats come out of the satchel and are used up | as written | [battle_screen.gd](../../../../src/battle/battle_screen.gd) | [battle_screen](../../../../tests/test_battle_screen.gd) · [hand_feeding](../../../../tests/test_hand_feeding.gd) |
| Food does not win everybody; the wary and the aggressive have to be calmed first | as written | [battle_state.gd](../../../../src/battle/engine/battle_state.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) |
| Treats never restore HP, and a friend does not count as beaten | as written | [battle_state.gd](../../../../src/battle/engine/battle_state.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) |
| Rare creatures are memorable to find, not a matter of luck | as written | [drove.gd](../../../../src/world/features/drove.gd) · [slag.gd](../../../../src/world/features/slag.gd) | [drovewyrm](../../../../tests/test_drovewyrm.gd) · [hodmadross](../../../../tests/test_hodmadross.gd) |
| The loop of seven steps, from the town and back to it | as written | [story_guide.gd](../../../../src/game/story_guide.gd) | [gamepad_story](../../../../tests/test_gamepad_story.gd) |

## The familiar

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Has a name, goes along, takes no place in the party, never battles | as written | [familiar.gd](../../../../src/game/familiar.gd) | [familiar](../../../../tests/test_familiar.gd) · [game_session](../../../../tests/test_game_session.gd) |
| What it has learned stays, and is never equipped | as written | [adaptations/](../../../../src/data/adaptations/) | [familiar](../../../../tests/test_familiar.gd) · [burrow](../../../../tests/test_burrow.gd) · [tracking](../../../../tests/test_tracking.gd) · [swimming](../../../../tests/test_swimming.gd) · [gliding](../../../../tests/test_gliding.gd) |
| One can see what it has learned | as written | [familiar.gd](../../../../src/world/features/familiar.gd) | [familiar](../../../../tests/test_familiar.gd) · [familiar_sprites](../../../../tests/test_familiar_sprites.gd) |
| Lights dark places | as written | [hollow_dark.gd](../../../../src/world/features/hollow_dark.gd) | [familiar](../../../../tests/test_familiar.gd) |
| Digs into tunnels and turns up buried things | as written | [burrow.gd](../../../../src/world/features/burrow.gd) | [burrow](../../../../tests/test_burrow.gd) |
| Follows creatures by scent and signs | as written | [tracking.gd](../../../../src/world/features/tracking.gd) | [tracking](../../../../tests/test_tracking.gd) |
| Swims through deep water | as written | [pond.gd](../../../../src/world/features/pond.gd) | [swimming](../../../../tests/test_swimming.gd) |
| Glides across gaps | as written | [gap_feature.gd](../../../../src/world/gap_feature.gd) | [gliding](../../../../tests/test_gliding.gd) |
| Moves natural obstacles | as written | [heavy_feature.gd](../../../../src/world/heavy_feature.gd) | [moving](../../../../tests/test_moving.gd) |
| Reveals spirits and hidden paths | as written | [spirits.gd](../../../../src/world/features/spirits.gd), [fen.gd](../../../../src/world/features/fen.gd) | [spirits](../../../../tests/test_spirits.gd), [fen](../../../../tests/test_fen.gd) |
| Speaks with ancient creatures | as written | [listening.gd](../../../../src/world/features/listening.gd) | [listening](../../../../tests/test_listening.gd) |
| What it becomes *may* make people ask where creatures end | as written | [wondering.gd](../../../../src/game/wondering.gd) | [wondering](../../../../tests/test_wondering.gd) |

## Affinities

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| The whole table: 2x, half, both at once, else neutral | as written; also compared with the table in the vision, line by line | [affinities/](../../../../src/data/affinities/) · [battle_rules.gd](../../../../src/battle/battle_rules.gd) | [battle_rules](../../../../tests/test_battle_rules.gd) |
| 14 affinities, Nature is called Plant | as written | [affinities/](../../../../src/data/affinities/) | [battle_rules](../../../../tests/test_battle_rules.gd) |
| New ones need no new battle code; a creature may have two | as written | [battle_rules.gd](../../../../src/battle/battle_rules.gd) | [battle_rules](../../../../tests/test_battle_rules.gd) · [workbench](../../../../tests/test_workbench.gd) |
| An advantage matters, but does not decide a battle alone | as written, **test new**: the better affinity wins about four of five duels at the same level | [battle_rules.gd](../../../../src/battle/battle_rules.gd) | [encounter_balance](../../../../tests/test_encounter_balance.gd) |
| Ampust is Ghost and Bug, Srmimilghel is Earth and lives in its clearing; the owner's pictures stay as they are | as written, **test new** | [creatures/](../../../../src/data/creatures/) | [content](../../../../tests/test_content.gd) · [world_scenery](../../../../tests/test_world_scenery.gd) · [attachment_points](../../../../tests/test_attachment_points.gd) |

All fourteen affinities have a creature.

## Battles

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Turns only; statistics, moves, affinities, statuses and choices decide, never dodging | as written | [battle_state.gd](../../../../src/battle/engine/battle_state.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) · [battle_engine_play](../../../../tests/test_battle_engine_play.gd) |
| Up to six in the party, one on the field; the player sends one out | as written; the first in the party goes, and the player sets that order before | [game_session.gd](../../../../src/game/game_session.gd) | [game_session](../../../../tests/test_game_session.gd) · [battle_engine](../../../../tests/test_battle_engine.gd) |
| Name, level, HP and status of the opponent stay visible | as written, **test of the level new** | [battle_card.gd](../../../../src/battle/battle_card.gd) | [battle_screen](../../../../tests/test_battle_screen.gd) |
| Large commands for mouse, controller and touch; green, mint, teal and cream | as written | [battle_button.gd](../../../../src/battle/battle_button.gd) · [battle_layout.gd](../../../../src/battle/battle_layout.gd) | [battle_screen](../../../../tests/test_battle_screen.gd) · [battle_ui_art](../../../../tests/test_battle_ui_art.gd) · [upright](../../../../tests/test_upright.gd) |
| Three techniques and one Instinct that does no damage; several Instincts are known, one is equipped | as written | [creature_instance.gd](../../../../src/data/creature_instance.gd) | [creature_instance](../../../../tests/test_creature_instance.gd) · [content](../../../../tests/test_content.gd) |
| Instincts protect, change statistics, heal, cleanse, prepare a counter | as written | [move_effect.gd](../../../../src/data/move_effect.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) · [content](../../../../tests/test_content.gd) |
| Instincts *may* change priority or help a later switch | as written: Breathing Hole and Warm Place | [move_effect.gd](../../../../src/data/move_effect.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) · [content](../../../../tests/test_content.gd) |
| A turn is a move, a switch or withdrawing where that is allowed; priority, then speed | as written | [battle_state.gd](../../../../src/battle/engine/battle_state.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) |
| Switching matters | as written: a player who switches when it is better wins clearly more often, and one who does it all the time hardly ever | [battle_state.gd](../../../../src/battle/engine/battle_state.gd) | [switching](../../../../tests/test_switching.gd) · [switching_screen](../../../../tests/test_switching_screen.gd) |
| Some techniques punish a switch | as written: the opponent's do, and the player's when Corin calls somebody back | [opponent_choice.gd](../../../../src/battle/engine/opponent_choice.gd) | [battle_engine](../../../../tests/test_battle_engine.gd) · [switching_screen](../../../../tests/test_switching_screen.gd) |
| Wild battles have fewer than six opponents, large ones are for the rival and the story | as written, **test new**: wild ones are alone, Corin has three, or four against six; after the three decisions his full match is four to six against as many, six against six for a full party | [encounters/](../../../../src/data/encounters/) · [full_match.gd](../../../../src/game/full_match.gd) | [battle_screen](../../../../tests/test_battle_screen.gd) · [reach](../../../../tests/test_reach.gd) · [encounters](../../../../tests/test_encounters.gd) · [full_match](../../../../tests/test_full_match.gd) · [full_match_balance](../../../../tests/test_full_match_balance.gd) |

## Experience and recovery

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| EXP for beating and for befriending | as written | [progress_rules.gd](../../../../src/progress/progress_rules.gd) | [progress_rules](../../../../tests/test_progress_rules.gd) · [progress](../../../../tests/test_progress.gd) · [pool](../../../../tests/test_pool.gd) |
| 420 to 800 for the first level, by species, then 250 more each time | as written | [creature_instance.gd](../../../../src/data/creature_instance.gd) | [creature_instance](../../../../tests/test_creature_instance.gd) · [content](../../../../tests/test_content.gd) |
| Evolution and new moves at levels that each species sets in its data | as written | [creatures/](../../../../src/data/creatures/) | [content](../../../../tests/test_content.gd) · [progress](../../../../tests/test_progress.gd) |
| No potions, no item heals | as written, **test new** | [item_use.gd](../../../../src/game/item_use.gd) | [item_use](../../../../tests/test_item_use.gd) · [battle_engine](../../../../tests/test_battle_engine.gd) |
| Moves heal, protect and cleanse, in battle and between battles | as written | [tending.gd](../../../../src/game/tending.gd) | [tending](../../../../tests/test_tending.gd) · [battle_engine](../../../../tests/test_battle_engine.gd) · [move_balance](../../../../tests/test_move_balance.gd) |
| Doctors heal in town; rest heals in safe places | as written | [clinic.gd](../../../../src/world/features/clinic.gd) | [clinic](../../../../tests/test_clinic.gd) · [clinic_inside](../../../../tests/test_clinic_inside.gd) · [farms](../../../../tests/test_farms.gd) · [burrow](../../../../tests/test_burrow.gd) |
| Ways are made for this, not for a bag of potions | as written, by simulation | [readiness.gd](../../../../src/game/readiness.gd) | [route_balance](../../../../tests/test_route_balance.gd) · [encounter_balance](../../../../tests/test_encounter_balance.gd) |

## Satchel

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| A slim choice of pockets left, the list in the middle, picture, words and action right | as written, **test new**; in an upright window they stand one below the other | [inventory_screen.gd](../../../../src/ui/inventory/inventory_screen.gd) | [satchel_art](../../../../tests/test_satchel_art.gd) · [item_use](../../../../tests/test_item_use.gd) |
| Pockets for tools, key items, treats, cosmetics and materials | as written | [inventory_item_definition.gd](../../../../src/data/inventory_item_definition.gd) | [inventory_model](../../../../tests/test_inventory_model.gd) · [satchel_art](../../../../tests/test_satchel_art.gd) |
| Brass, iron, leather, parchment; clarity first | partly **[14]**: tests hold palette and size, the rest is by eye | [gen/](../../../../assets/gen/) | [satchel_art](../../../../tests/test_satchel_art.gd) |

## Story

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Railway, mill and farms close the old ways; the player meets those who try to understand them | as written, in a small part | [rival.gd](../../../../src/world/features/rival.gd) · [farm_folk.gd](../../../../src/world/features/farm_folk.gd) | [encounters](../../../../tests/test_encounters.gd) · [old_path](../../../../tests/test_old_path.gd) |
| No answer is obviously the perfect one | as written | [path_decision.gd](../../../../src/game/path_decision.gd) | [old_path](../../../../tests/test_old_path.gd) · [encounter_balance](../../../../tests/test_encounter_balance.gd) |
| Different *communities* want to preserve, adapt, move, manage, exploit or control | as written, **test new**: before each of the three decisions three or four of the four groups propose an answer of their own, every stance at least once, control by those who need the fields and the rails safe; see [The neighbors propose](proposals.md). The groups are those of one valley, not of more settlements | [proposals.gd](../../../../src/game/proposals.gd) | [proposals](../../../../tests/test_proposals.gd) |

## Technical direction

| Rule | Verdict | Code | Test |
| --- | --- | --- | --- |
| Godot 4, GDScript, Compatibility renderer, web builds from the start | as written, **test of the renderer new** | [project.godot](../../../../project.godot) · [export_presets.cfg](../../../../export_presets.cfg) | [export_presets](../../../../tests/test_export_presets.gd) · [content_export](../../../../tests/test_content_export.gd) |
| Rules of battle without chance, apart from screens, animation and the save | as written | [engine/](../../../../src/battle/engine/) | [battle_engine_play](../../../../tests/test_battle_engine_play.gd) |
| A new creature needs data and pictures, no code | as written | [A new creature](new-creature.md) · [workbench/](../../../../workbench/) | [workbench](../../../../tests/test_workbench.gd) · [content](../../../../tests/test_content.gd) |
| A creature's data names what the vision lists | partly **[16]**: the points for cosmetics are not named in it; the battle picture serves as the portrait **[10]**. Each species has a growth of its own, **test new** | [creature_definition.gd](../../../../src/data/creature_definition.gd) | [content](../../../../tests/test_content.gd) · [tempers](../../../../tests/test_tempers.gd) · [growth](../../../../tests/test_growth.gd) |
| Affinities, moves, traits, statuses, recruitment and adaptations are data, too | as written | [content_catalog.gd](../../../../src/data/content_catalog.gd) | [content](../../../../tests/test_content.gd) |
| An editor tool for creatures | later, but there already | [workbench/](../../../../workbench/) | [workbench](../../../../tests/test_workbench.gd) |

## First playable prototype

| Line | Verdict | Test |
| --- | --- | --- |
| One settlement with a working clinic | as written: Brassleaf | [clinic](../../../../tests/test_clinic.gd) · [clinic_inside](../../../../tests/test_clinic_inside.gd) |
| One nearby biome | as written: Fernwood | [world_scenery](../../../../tests/test_world_scenery.gd) · [world_walks](../../../../tests/test_world_walks.gd) |
| About six creatures for battle | as written: 19 species | [content](../../../../tests/test_content.gd) · [reach](../../../../tests/test_reach.gd) |
| A part of the affinities | as written: all 14 | [battle_rules](../../../../tests/test_battle_rules.gd) · [content](../../../../tests/test_content.gd) |
| A party of up to six, one active | as written | [game_session](../../../../tests/test_game_session.gd) · [battle_engine](../../../../tests/test_battle_engine.gd) |
| Four moves, with Instincts and healing by creatures | as written | [content](../../../../tests/test_content.gd) · [battle_engine](../../../../tests/test_battle_engine.gd) |
| One friend without a battle that means something | as written: Brackenewt at the choked pool | [pool](../../../../tests/test_pool.gd) |
| The named familiar and one lasting adaptation | as written: the glow | [familiar](../../../../tests/test_familiar.gd) |
| Names, and a few cosmetics for head or neck | as written: ten | [party_screen](../../../../tests/test_party_screen.gd) · [cosmetics](../../../../tests/test_cosmetics.gd) |
| One rival and one guardian | as written: Corin and Antlermoth | [encounters](../../../../tests/test_encounters.gd) |
| One decision that changes town and nature visibly | as written: the spring | [water_decision](../../../../tests/test_water_decision.gd) |
| Desktop and browser builds | partly **[15]**: programs have played all of them, no person the one for Windows | [export_presets](../../../../tests/test_export_presets.gd) · [content_export](../../../../tests/test_content_export.gd) |

The question behind it, whether all this is a *satisfying* loop, no test can answer **[15]**.

## Not as written

**Small** is some data or one test, **medium** one pull request, **large** several.

| | What | Size | Proposal |
| --- | --- | --- | --- |
| 1 | No relationships with communities or groups | done | Four groups remember what the player did, and greet, help, fall silent or go aside, without a number, see [People remember](remembrance.md). A proposal for the owner |
| 2 | Obstacles, spirits and ancient creatures were on branches only | done | In the main line since [#104](https://github.com/scbrown/nokomon/pull/104) |
| 3 | The first of Beast was on a branch only | done | In the main line since [#104](https://github.com/scbrown/nokomon/pull/104) |
| 4 | The familiar only had words for a decision | done | One lasting habit for each of the five answers, see [Features of the world](features.md#what-a-decision-leaves-with-the-familiar) |
| 5 | Hour and rain meant nothing to most creatures at the farms | done | One habit for each species there, see [Time and weather](time-and-weather.md) |
| 6 | Switching was hardly worth it: whoever did it when it was better won no more battles than whoever never did | done | Whoever is sent in is fresh, see [Changing places](battle-rules.md#changing-places) |
| 7 | No opponent ever switched, so four techniques promised something that could not happen | done | Corin calls somebody back once in a battle, and the shown intent says so |
| 8 | No Instinct for priority or for a later switch | done | Breathing Hole and Warm Place, each with an effect of its own |
| 9 | All species chose their moves by the same rules | done | Four [tempers](battle-rules.md#tempers) in the data; the Field Journal tells them after three battles |
| 10 | No portrait of its own | done | The owner has said that the battle picture serves as the portrait. It does so everywhere |
| 11 | Nothing read the rarity, and the habitat only picked the leaf on a page of the journal | done | The Field Journal says both in words once the player knows how a species lives |
| 12 | Nobody wondered what the familiar is becoming | done | Three people do, once it has learned three things and once it has learned all eight |
| 13 | The dangerous guardian was no dilemma | done | A gatherer lives from the caps that Antlermoth guards; the player drives it out with light, leaves the Hollow to it, or gathers by its sleep, see [The caps that Antlermoth guards](hollow-caps.md) |
| 14 | Look, time and mood are judged by eye only | small | The owner looks once at pictures of all places and says yes or no |
| 15 | No person has played the Windows build, and no stranger the whole story | small | One evening with one or two people and a list of questions |
| 16 | The points where cosmetics sit come from the pixel sources by the creature's ID, not from its data. Growth is in the data now: each species grows in its own way, by the same sum | small | The points in the creature's data |

## More than the vision

[What the game does beyond the vision](../beyond/README.md) has all of it, with the reasons.

## Left out on purpose

Multiplayer, trading, more regions and creatures than the prototype needs, Shadow and Void, and other
later affinities such as Light, Storm, Dream or Sound. Nothing in the game hints at them, and the rules of
battle could carry turn-based play between two people without a rewrite.
