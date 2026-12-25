# Engine, session and facts

**Battle engine** (`src/battle/engine/`, no nodes, no input, no timers):

```gdscript
class_name BattleState extends RefCounted
enum Kind { WILD, RIVAL, GUARDIAN }
static func create(player_party: Array[CreatureInstance], enemy_party: Array[CreatureInstance], kind: Kind) -> BattleState
func opening_events() -> Array[BattleEvent]         # who came in and what their traits did
func active(side: int) -> CreatureInstance          # 0 is the player, 1 the opponent
func available_actions(side: int) -> Array[BattleAction]
func enemy_intent() -> StringName                   # strike, guard, hinder, recover, switch; "" if it will miss its turn
func submit(player_action: BattleAction) -> Array[BattleEvent]   # resolves the whole turn
func needs_replacement() -> bool
func replace_fainted(party_index: int) -> Array[BattleEvent]
func result() -> StringName                         # "", won, lost, withdrawn, befriended
func to_dict() -> Dictionary
static func from_dict(data: Dictionary) -> BattleState
```

`BattleEvent` has `kind: StringName`, `side: int` and `data: Dictionary`; its
script lists every kind. The screen only plays events back; it never computes a
result. Make a `BattleAction` with `use_move(id)`, `switch_to(index)`, `offer()`
or `withdraw()`. The battle changes the creatures it is given, so HP and lasting
statuses are theirs afterwards. It knows no items: whoever submits `offer()` takes
the treat from the satchel.

**Session** (`src/game/game_session.gd`): owns the party, the sanctuary, the
inventory and `WorldState`, and does the saving. Screens and features change the
game only through it, then call `save()`, which does nothing during a battle.

```gdscript
class_name GameSession extends RefCounted
var party: Array[CreatureInstance]
var sanctuary: Array[CreatureInstance]
var inventory: InventoryModel
var world_state: WorldState
func save() -> bool
var familiar: Familiar
signal friends_changed                                # who is where, and what anybody wears
func add_friend(creature: CreatureInstance) -> bool   # false if it went to the sanctuary
func swap_places(first: int, second: int) -> void     # in the party
func exchange(party_index: int, sanctuary_index: int) -> bool   # false if refused; the index after the last is a free place
func wearer_of(accessory_id: StringName) -> Wearer    # a creature or the familiar
func dress(who: Wearer, accessory_id: StringName) -> bool
func undress(who: Wearer, point_name: StringName) -> void
func next_fighter() -> CreatureInstance               # null when every one has fainted
func needs_care() -> bool                             # hurt, with a status, or has tended
func tend(healer: int, patient: int) -> int           # HP restored, or -1 if refused; rules in Tending
func heal_party() -> void                             # HP, status and tending
```

What goes into a save and back is decided in `_make_save` and `_read_save`.

`Wearer` (`src/data/wearer.gd`) is whoever has a given name and can wear cosmetics:
`CreatureInstance` and `Familiar` (`src/game/familiar.gd`). The familiar's name and
outfit are world facts, so an old save needs no new version.

**Progress** (`src/progress/` for the rules, `src/ui/progress/` for the screen).
`main.gd` makes one call at the end of a battle that was won or that made a
friend, after the friend has joined:

```gdscript
await progress.after_battle(fighters, opponents, kind)
```

`fighters` are the creatures that were sent out, `opponents` those defeated or
befriended, `kind` a `BattleState.Kind`. It gives the EXP, saves, and then shows
the summary, the move choices and the evolutions. It returns when the player is
done, so a test that wins a battle has to press the key.

**World state** (`src/game/world_state.gd`), exactly:

```gdscript
class_name WorldState
extends RefCounted
## Lasting facts about this play-through, by stable ID. Values are bool, int or
## String, so a save can hold them without knowing what they mean.

signal changed(key: StringName)

var _facts: Dictionary[StringName, Variant] = {}


func get_fact(key: StringName, default_value: Variant = false) -> Variant:
	return _facts.get(key, default_value)


func set_fact(key: StringName, value: Variant) -> void:
	assert(value is bool or value is int or value is String)
	if _facts.get(key) == value:
		return
	_facts[key] = value
	changed.emit(key)


func encode() -> Dictionary:
	var result := {}
	for key in _facts:
		result[String(key)] = _facts[key]
	return result


static func decode(data: Dictionary) -> WorldState:
	var state := WorldState.new()
	for key in data:
		var value = data[key]
		if value is float and value == floorf(value):
			value = int(value)
		if key is String and (value is bool or value is int or value is String):
			state._facts[StringName(key)] = value
	return state
```

Facts in use: `familiar_name`, `familiar_head` and `familiar_neck` (the ID of what
it wears there, or empty), `party_explained`, `battle_pace_explained`, `keys_used` (one
bit for each entry of `KeyLine.KEYS`), `adaptation_glow`,
`adaptation_burrow`, `burrow_stones_cleared` (0 to 2), `tunnel_open`, `den_found`,
`adaptation_track`, `shelter_open` (the way to Kilnvole's day shelter is found),
`shelter_watched` (the small ones have been seen there),
`adaptation_swim`, `pond_found`, `pond_line_across` (the line is around the far post),
`pond_stone_read`, `pond_ferry_seen` (somebody was seen being taken over in the evening),
`boulder_rolled` (0 to 3), `adaptation_move`, `glade_bird_sat` (a bird has sat on the player),
`hollow_tree_fell` (the day on which the dead tree fell), `farms_ditch_open`,
`nurse_log` (`left` or `broken`) and `nurse_log_day` (the day of that answer),
`adaptation_reveal`, `graves_found`, `graves_stone_laid`, `fen_crossed`, `fen_stone_read`, and
`spirit_seen_` with the ID of a file in `src/data/spirits/`,
`adaptation_glide`, `glided_bank`, `glided_sand`, `glided_cleft` (the player has been over
there), `surveyors_tin_found`, `birds_map_read`,
`farms_found`, `landmark_mill`, `landmark_old_path`, `landmark_split_oak`,
`landmark_ring`, `farms_field_left` and `farms_underpass_built` (both set with
`old_path_goes`: `through`, `around` or `lane`), `old_path_farmer_heard`,
`old_path_keeper_heard`, `old_path_herd_seen`, `old_path_herd_seen_again`, `lane_idea`,
`lane_props`, `lane_stone` and `lane_stakes` (what a lane needs), `stall_loaf_ready` and
`herd_spores_ready` (each rest brings one), `drove_alone_since` (the day since which no herd
will come through Fernwood; the moss grows from then on), `rival_beaten_again`,
`adaptation_listen`, `old_heard_` with `antlermoth`, `hodmadross` or `drovewyrm` (the pictures of the
latest talk, with commas between), `old_answer` (`people`, `creatures`, `both` or `nobody`),
`old_line_found` (the `old_path_goes` whose line was found) and `old_row_walked`,
`doctor_met` (the doctor has spoken of the letter),
`slag_lime_open`, `slag_pond_drunk` (0 to 2), `slag_last_drink` (the day) and `slag_tended`
(see [What the slag leaves behind](hodmadross.md)), `dug_up_` with the name of a find in `buried.gd`, `pool_snags_cleared` (0 to 3),
`milliner_met`, `milliner_making`, `milliner_since_day` and `gathered_` with the ID of a
material, see [The milliner](milliner.md),
`brackenewt_joined`, `rival_beaten`, `guardian_calmed`, `corin_vale_lost_with` and
`hollow_guardian_lost_with` (how near a defeat there was, in percent), `water_goes_to` (`town`
or `pool`), `mill_treat_ready` (a treat waits at the mill), and `befriended_` with
the spawn ID, such as `befriended_mossling`. For the Tarrier there are `tarrier_evenings`
(0 to 2, on how many the player kept it company), `tarrier_last_day` (the day of the last
one), `tarrier_stays` (1 once it has gone back into the town by itself, 2 once it has greeted
the player there), `tarrier_told` (how much the porter has told, 0 to 2) and
`tarrier_romped` (the day of the last romp). The journal adds `journal_seen_` (a spawn
ID or a key of `FieldJournal.PLACES`), `journal_met_` (a key of `FieldJournal.WAYS`),
`journal_sheltered_` (seen asleep in its hiding place), `journal_watched_`, `journal_battled_`,
`journal_fought_` (in how many battles one was on the field, at most 3),
`journal_travelled_` (seconds of walking together, at most 180) and `journal_friend_`, each
with the species ID.

For the habitats there are `habitat_beaten_`, `habitat_beaten_day_`, `habitat_beaten_kind_`
(how many wild creatures, on which day, and the last one's species), `habitat_flowers_`
(patches in flower), `habitat_changed_day_` (the last change for good) and
`habitat_taken_day_` (something was picked), each with `pool`, `fernwood`, `farms`, `pond` or
`icehouse`. The journal keeps `journal_place_` (how it looked) and `journal_place_notes_`
(what was noticed, by ID) for each. A save without them is one where nothing happened lately,
so the version of the save stays.

For [what people remember](remembrance.md) there are `farms_sheaves_in`, `town_barrel_filled`,
`pool_last_carried` and `nurse_log_tended` (the work that makes up for something),
`people_worn_day_` with a habitat (the last day on which it was worn out), `people_gave_` with a
person (they have handed something over) and `people_told` (who has said what last, as
`person=memory` with commas between). A save without them is one where nobody has said anything yet.
