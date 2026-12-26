extends RefCounted
## The route through the story, from docs/book/src/making/story.md, in small steps.
##
## Each step has an ID, a title, the seconds of play it may take, the steps it
## builds on (`needs`) and two functions. `missing` returns why the step cannot be
## tried because the game does not have it yet, or nothing. `run` plays it and
## returns what went wrong, or nothing. A step is done only when the game's own
## state says so, never because the keys were pressed.

const BattleMind := preload("battle_mind.gd")
const LivingWorld := preload("living_world.gd")
const Farms := preload("res://src/world/features/farms.gd")
const FarmFolk := preload("res://src/world/features/farm_folk.gd")
const Landmarks := preload("res://src/world/features/landmarks.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const Herd := preload("res://src/world/features/herd.gd")
const Rival := preload("res://src/world/features/rival.gd")
const BreadStall := preload("res://src/world/features/bread_stall.gd")
const NestWatch := preload("res://src/world/features/nest_watch.gd")
const Footprints := preload("res://src/world/features/footprints.gd")
const Shelter := preload("res://src/world/features/shelter.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Fen := preload("res://src/world/features/fen.gd")

const NOT_YET := "not in the game yet: "
## A full match may take this long, see tests/test_full_match_balance.gd.
const FULL_MATCH_TURNS := 240
## Lines that have a picture of their own when they are said.
const PICTURED_WORDS := {
	"asked": "A full match, Corin's", "valley": "the two of us", "gift": "spare pair of railway spectacles",
}
const FAMILIAR_NAME := "Pip"
const FRIEND_NAME := "Tuffet"
const NEWT_NAME := "Puddle"
const SPECIES_WANTED := 6
const AFFINITIES_WANTED := 5
## Battles after which training for one thing is given up.
const MOST_TRAINING := 40
## In the clinic, in source pixels like everything in ClinicInside.
const BEFORE_DESK := Vector2(272, 284)
const BEFORE_SHELTER := Vector2(70, 24)
## The ways to play. In the last two the player goes nowhere but where the hint of
## the game says; "badly" also strikes with anything and never heals by itself.
const ALL := "all"
const FARMS := "farms"
const TRACKS := "tracks"
const WATER := "water"
const SPIRITS := "spirits"
const PATHS := "paths"
const FULL := "full"
const HINTS := "hints"
const BADLY := "badly"
## So often may following the hint lead to nothing before it counts as stuck.
const MOST_IN_VAIN := 8
## In the clinic, beside the bed whose blanket is turned back.
const BESIDE_BED := Vector2(120, 226)
## How far a walk may go before the game saves it, with a little to spare.
const WALK_SECONDS := Main.WALK_SECONDS + 1.0
const TOWN := "town"
const POOL := "pool"

var player: Node
var goal := BattleMind.Goal.WIN
var results: Dictionary[String, String] = {}
## What the report says about a step that is done.
var remark := ""
## The steps for what lives beside the story.
var life: LivingWorld

var _before: Dictionary[String, Image] = {}
var _wants_healing_picture := false
var _wants_techniques_picture := false
## Species that have stood in a battle.
var _met: Dictionary[StringName, bool] = {}
## What was said and asked in the last talk with Corin.
var _heard := ""


func _init(story_player: Node) -> void:
	player = story_player
	life = LivingWorld.new(self)
	player.mind.on_first_turn = _on_first_turn
	player.mind.on_healing = func() -> void:
		if _wants_healing_picture:
			_wants_healing_picture = false
			await player.take("healing")
	player.mind.on_techniques = func() -> void:
		if _wants_techniques_picture:
			_wants_techniques_picture = false
			await player.take("techniques")


## What the steps after a restart have to know of those before it.
func carry() -> Dictionary:
	var before := {}
	for id in _before:
		before[id] = Marshalls.raw_to_base64(_before[id].save_png_to_buffer())
	return {"results": results, "met": _met.keys(), "before": before, "heard": life.heard.keys()}


func take_up(carried: Dictionary) -> void:
	for id: String in carried.get("results", {}):
		results[id] = carried.results[id]
	for id: String in carried.get("met", []):
		_met[StringName(id)] = true
	for sound: String in carried.get("heard", []):
		life.heard[sound] = true
	for id: String in carried.get("before", {}):
		var image := Image.new()
		image.load_png_from_buffer(Marshalls.base64_to_raw(carried.before[id]))
		_before[id] = image


func steps(part: String) -> Array[Dictionary]:
	match part:
		"restart":
			var kept: String = "kept_" + player.order.answer if player.order.has("answer") else "kept"
			return [
				_step(kept, "After a restart all of it is still there", 120, [], _see_all_is_kept, _not_saved),
			]
		"other":
			return [
				_step("decide_other", "Decide for the pool instead", 180, [], _decide.bind(POOL), _no_sluice),
				_step("town_other", "Look at the town without the water", 120, ["decide_other"], _look_at_town.bind(POOL), _no_sluice),
				_step("pool_other", "Look at the pool with the water", 120, ["decide_other"], _look_at_pool.bind(POOL), _no_sluice),
			]
		"path":
			return _path_steps(player.order.answer)
		"full":
			return _full_steps()
	match player.order.get("way", ALL):
		ALL:
			pass
		FARMS:
			return _farm_steps()
		TRACKS:
			return _track_steps()
		WATER:
			return _water_steps()
		SPIRITS:
			return _spirit_steps()
		_:
			return _guided_steps()
	var whole: Array[Dictionary] = [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("town_before", "Look at the dry town and hear what it needs", 120, ["familiar"], _look_at_town.bind("")),
		_step("mossling", "Befriend Mossling with a treat", 180, ["familiar"], _befriend_mossling),
		_step("name_friend", "Give Mossling a name", 60, ["mossling"], _name_friend),
		_step("dress", "Dress it", 90, ["mossling"], _dress),
		_step("satchel", "Look through the satchel and use something", 90, ["familiar"], _look_through_satchel),
		_step("keys", "Use every key once, and see their line go away", 60, ["satchel"], _use_every_key),
		_step("journal", "Read about it in the Field Journal", 90, ["mossling"], _read_journal),
		_step("milliner", "Give the milliner what somebody has thrown away", 240, ["familiar"], life.give_to_milliner),
		_step("two_fit", "Have two creatures fit to battle", 300, ["mossling"], _have_two_fit),
		_step("heal", "Get hurt and heal at the clinic", 400, ["mossling"], _get_hurt_and_heal),
		_step("clinic_room", "See the clinic and the sanctuary behind it", 90, ["heal"], _see_clinic_room),
		_step("pool_before", "Free the pool from its snags", 180, ["familiar"], _free_pool),
		_step("brackenewt", "Befriend Brackenewt without a battle", 60, ["pool_before"], _befriend_brackenewt),
		_step("four_moves", "Battle with own techniques, an Instinct and healing moves", 1200, ["mossling"], _use_four_moves),
		_step("learn_move", "Learn a move", 2400, ["mossling"], _learn_move),
		_step("evolve", "Evolve a creature", 3600, ["mossling"], _evolve),
		_step("trampled", "See what so many battles leave behind", 240, ["evolve"], life.see_trampled_ground),
		_step("glow", "Learn the glow in the ferns", 120, ["familiar"], _learn_glow),
		_step("full_party", "Fill the party with six friends", 1800, ["mossling", "brackenewt"], _fill_party),
		_step("six_species", "Meet six kinds of creatures in battle or as friends", 1200, ["mossling"], _meet_six_species),
		_step("walk_on", "Walk on, and close the game without a word to it", 120, ["familiar"], _walk_on),
		_step("reopened", "Open it again: all of it is still there", 60, [], _see_nothing_is_lost),
		_step("pond", "Walk south out of the town to the ice pond", 180, ["familiar"], _walk_to_pond),
		_step("swim", "Stand still on the jetty until the familiar swims", 180, ["pond"], _learn_to_swim),
		_step("across", "Send the line over and pull the raft across", 180, ["swim"], _cross_pond),
		_step("stone", "Read the stone in the water and look at the hollows", 180, ["across"], _look_over_there),
		_step("evening", "Wait for the evening and see who is taken over", 900, ["stone"], _watch_ferry),
		_step("back", "Go back over the water into the town", 180, ["stone"], _come_back_over),
		_step("homeward", "See the people of Brassleaf go in for the night", 1000, ["familiar"], life.watch_them_go_home),
		_step("night", "Sleep until the evening and walk about at night", 600, ["heal"], _see_the_night),
		_step("graves", "Sleep until the evening and walk to the old graves", 300, ["heal"], _walk_to_graves_at_dusk),
		_step("seventh", "Stand still with the one who counts", 180, ["graves"], _learn_to_show),
		_step("laid", "Lay a stone for the seventh", 90, ["seventh"], _lay_seventh_stone),
		_step("over", "Go over the fen behind her", 400, ["laid"], _go_over_fen),
		_step("far_stone", "Read the stone on the far bank", 90, ["over"], _read_far_stone),
		_step("fen_back", "Come back behind her", 240, ["over"], _come_back_over_fen),
		_step("wader", "See who stands under the mill wheel after dusk", 300, ["fen_back"], _see_wader_at_dusk),
		_step("written", "Read about them in the Field Journal", 60, ["wader"], _read_about_spirits),
		_step("rain", "Meet somebody in the rain", 1500, ["heal"], _meet_in_the_rain),
		_step("fitting", "Fetch what the milliner has made, and say who wears it", 240, ["milliner"], life.fetch_from_milliner),
		_step("pool_life", "See who has come back to the pool", 240, ["pool_before"], life.see_who_came_back),
		_step("boulder", "Lean on the boulder with a Mossbarrow until the familiar can do it", 240, ["glow"], life.lean_on_the_boulder),
		_step("log", "Look who lives in the log on the path, and walk around it", 90, ["boulder"], life.walk_around_the_log),
		_step("corin", "Beat Corin", 3000, ["two_fit"], _beat_corin, _no_feature.bind("Rival", "the rival")),
		_step("hollow", "Walk into the Hollow with the light", 120, ["glow"], _enter_hollow),
		_step("tree", "Push the dead tree over and let some light in", 120, ["hollow", "boulder"], life.move_together.bind("DeadTree", Vector2(2145, 918), Vector2.RIGHT)),
		_step("antlermoth", "Calm Antlermoth", 3000, ["hollow"], _calm_antlermoth, _no_feature.bind("Guardian", "the guardian")),
		_step("turns", "Take turns with Antlermoth until the familiar listens", 240, ["antlermoth"], life.take_turns),
		_step("decide", "Decide for the town", 180, ["antlermoth"], _decide.bind(TOWN), _no_sluice),
		_step("town_after", "Look at the town with the water", 180, ["decide"], _look_at_town.bind(TOWN), _no_sluice),
		_step("pool_after", "Look at the pool without the water", 180, ["decide"], _look_at_pool.bind(TOWN), _no_sluice),
		_step("farms", "Walk west to the farms", 180, ["familiar"], _walk_to_farms),
		_step("farm_folk", "Hear what the people there have to say", 180, ["farms"], _hear_farm_folk),
		_step("ditch", "Roll the stone out of the ditch", 120, ["farms", "boulder"], life.move_together.bind("DitchStone", FarmsLayout.at(Vector2(690, 717)), Vector2.RIGHT)),
		_step("slag", "Read the board at the goose pond and scuff a gap into the lime", 180, ["farms"], life.read_the_board),
		_step("snail", "Stand still while Hodmadross creeps over and drinks", 400, ["slag"], life.watch_it_drink),
		_step("snail_joins", "Ask it to come along", 120, ["snail"], life.take_it_along),
		_step("glide", "Let the birds on the railway bank teach the familiar to glide", 240, ["farms"], life.learn_to_glide),
		_step("bank", "Go over the railway bank on a line, and back", 120, ["glide"], life.go_over_the_bank),
		_step("sounds", "Hear every place, the night, the rain and the music", 60, ["decide"], life.listen),
		_step("save", "Save in the pause menu and leave", 60, ["familiar"], _save),
	]
	if not player.order.get("closes", false):
		whole = whole.filter(func(step: Dictionary) -> bool: return not step.id in ["walk_on", "reopened"])
	return whole


## The story for somebody who only follows the hints.
func _guided_steps() -> Array[Dictionary]:
	return [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("friend", "Follow the hints to a first friend", 1200, ["familiar"], _follow_hints.bind(
			func() -> bool: return _party().size() > 1)),
		_step("newt", "Follow them to Brackenewt", 2400, ["friend"], _follow_hints.bind(_fact.bind(&"brackenewt_joined"))),
		_step("glow", "Follow them to the glow", 1200, ["newt"], _follow_hints.bind(_fact.bind(&"adaptation_glow"))),
		_step("ready", "Follow them until they lead to Corin", 7200, ["glow"], _follow_hints.bind(_leads_to.bind(StoryGuide.RIVAL))),
		_step("corin", "Follow them until Corin is beaten", 7200, ["ready"], _follow_hints.bind(_fact.bind(&"rival_beaten"))),
		_step("ready_again", "Follow them until they lead to the Hollow", 7200, ["corin"], _follow_hints.bind(_leads_to.bind(StoryGuide.HOLLOW))),
		_step("antlermoth", "Follow them until Antlermoth is calm", 7200, ["ready_again"], _follow_hints.bind(_fact.bind(&"guardian_calmed"))),
		_step("decide", "Decide for the town", 180, ["antlermoth"], _decide.bind(TOWN)),
		_step("town_after", "Look at the town with the water", 180, ["decide"], _look_at_town.bind(TOWN)),
		_step("pool_after", "Look at the pool without the water", 180, ["decide"], _look_at_pool.bind(TOWN)),
		_step("save", "Save in the pause menu and leave", 60, ["familiar"], _save),
	]


## From a new game straight to the farms and back.
func _farm_steps() -> Array[Dictionary]:
	return [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("road", "Read the signpost and walk west to the farms", 120, ["familiar"], _walk_to_farms),
		_step("people", "Hear what the people there have to say", 180, ["road"], _hear_farm_folk),
		_step("galewit", "Stand still until Galewit joins", 240, ["road"], _wait_for_galewit),
		_step("lambcap", "Befriend Lambcap", 600, ["road"], _befriend_at_farms.bind(&"lambcap")),
		_step("sparchin", "Befriend Sparchin", 900, ["road"], _befriend_at_farms.bind(&"sparchin")),
		_step("ringram", "Meet Ringram", 600, ["road"], _meet_at_farms.bind(&"ringram")),
		_step("levinback", "Meet Levinback", 600, ["road"], _meet_at_farms.bind(&"levinback")),
		_step("landmarks", "Find all that is worth finding", 600, ["road"], _find_landmarks),
		_step("hay", "Sleep in the hay", 400, ["road"], _sleep_in_hay),
		_step("back", "Walk back to Brassleaf", 180, ["road"], _walk_back),
		_step("return", "Go to the farms once more", 180, ["back"], _go_there_again),
		_step("save", "Save there in the pause menu and leave", 60, ["return"], _save),
	]


## From a new game to the moss, and after the tracks of the night to their end.
func _track_steps() -> Array[Dictionary]:
	return [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("nose", "Watch a Mossling read the steps in the moss", 180, ["familiar"], _learn_to_track),
		_step("tracks", "Go after the familiar to the end of the tracks", 1200, ["nose"], _follow_tracks),
		_step("shelter", "See Kilnvole asleep, and wake nobody", 180, ["tracks"], _visit_shelter),
		_step("save", "Save in the pause menu and leave", 60, ["shelter"], _save),
	]


## The ice pond, from a new game: nobody needs the story for it.
func _water_steps() -> Array[Dictionary]:
	return [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("pond", "Walk south out of the town to the ice pond", 180, ["familiar"], _walk_to_pond),
		_step("swim", "Stand still on the jetty until the familiar swims", 180, ["pond"], _learn_to_swim),
		_step("across", "Send the line over and pull the raft across", 180, ["swim"], _cross_pond),
		_step("stone", "Read the stone in the water and look at the hollows", 180, ["across"], _look_over_there),
		_step("evening", "Wait for the evening and see who is taken over", 900, ["stone"], _watch_ferry),
		_step("back", "Go back over the water into the town", 180, ["stone"], _come_back_over),
		_step("save", "Save in the pause menu and leave", 60, ["swim"], _save),
	]


## The old graves, from a new game: nobody needs the story for them either.
func _spirit_steps() -> Array[Dictionary]:
	return [
		_step("menu", "Begin a new game in the start menu", 60, [], _begin_in_menu),
		_step("familiar", "Find the familiar and name it", 90, ["menu"], _name_familiar),
		_step("graves", "Walk north through Fernwood to the old graves", 240, ["familiar"], _walk_to_graves),
		_step("seventh", "Stand still with the one who counts", 180, ["graves"], _learn_to_show),
		_step("laid", "Lay a stone for the seventh", 90, ["seventh"], _lay_seventh_stone),
		_step("over", "Wait for dusk and go over the fen behind her", 900, ["laid"], _go_over_fen),
		_step("stone", "Read the stone on the far bank", 90, ["over"], _read_far_stone),
		_step("back", "Come back behind her", 240, ["over"], _come_back_over_fen),
		_step("wader", "See who stands under the mill wheel after dusk", 300, ["back"], _see_wader),
		_step("written", "Read about them in the Field Journal", 60, ["wader"], _read_about_spirits),
		_step("save", "Save in the pause menu and leave", 60, ["seventh"], _save),
	]


## On from a save after the water decision: both sides, the herd, one answer, and all that it
## changes. The names have the answer in them, because each answer is played in turn.
func _path_steps(goes: String) -> Array[Dictionary]:
	var id := func(name: String) -> String: return "%s_%s" % [goes, name]
	var steps: Array[Dictionary] = [
		_step(id.call("road"), "Walk west to the farms again", 240, [], _go_on_to_farms),
		_step(id.call("sides"), "Hear both sides of the old path", 240, [id.call("road")], _hear_both_sides),
		_step(id.call("before"), "Look at the bank, the field and the bread stall as they are", 600, [id.call("road")], _look_along_the_path.bind("")),
		_step(id.call("herd"), "Wait for dusk in the hay and watch the herd", 400, [id.call("sides")], _watch_herd),
	]
	var decided_after := "herd"
	if goes == PathDecision.LANE:
		steps.append(_step(id.call("work"), "Ask for a lane and work for it", 900, [id.call("herd")], _work_for_lane))
		decided_after = "work"
	steps.append_array([
		_step(id.call("decide"), "Decide: " + OldPath.OPTIONS[goes], 240, [id.call(decided_after)], _decide_path.bind(goes)),
		_step(id.call("herd_after"), "Watch the herd on the way that it goes now", 300, [id.call("decide")], _watch_herd_after.bind(goes)),
		_step(id.call("people"), "Hear what the farms say to it", 300, [id.call("decide")], _hear_farms_after.bind(goes)),
		_step(id.call("after"), "Look at the bank, the field and the bread stall now", 600, [id.call("decide")], _look_along_the_path.bind(goes)),
		_step(id.call("town"), "Hear what Brassleaf says to it", 300, [id.call("decide")], _hear_town_after.bind(goes)),
		_step(id.call("corin"), "Battle Corin and his new friend", 900, [id.call("decide")], _battle_corin_again.bind(goes)),
		_step(id.call("drove"), "Look for the herd on the lower path in Fernwood at dusk", 400, [id.call("decide")], life.see_the_herd_in_fernwood.bind(goes)),
		_step(id.call("morning"), "Look at the pool, the stall and the field the next morning", 400, [id.call("decide")], life.see_the_next_morning.bind(goes)),
	])
	# Whoever began with the other water has not been at the slag.
	if player.order.has("save") and JSON.parse_string(player.order.save).world.get(String(SlagWater.BEFRIENDED), false):
		steps.append(_step(id.call("waters"), "See what became of the two waters", 180, [id.call("decide")], life.see_the_waters_turn))
	steps.append_array([
		_step(id.call("places"), "Read what the journal says of the places", 60, [id.call("decide")], life.read_of_the_places),
		_step(id.call("save"), "Save in the pause menu and leave", 60, [id.call("road")], _save),
	])
	return steps


## On from a save after all three decisions: Corin asks for a full match, hears "not today",
## asks once in a day, and on the next one all of his battle all of the player's.
func _full_steps() -> Array[Dictionary]:
	return [
		_step("full_asked", "Hear Corin ask for a full match, and say not today", 300, [], _hear_full_match_asked),
		_step("full_once", "Talk to him again on the same day", 120, ["full_asked"], _hear_once_a_day),
		_step("full_match", "Sleep until the morning and play the full match", 3600, ["full_asked"], _play_full_match),
		_step("full_save", "Save in the pause menu and leave", 60, ["full_asked"], _save),
	]


func _step(id: String, title: String, limit: int, needs: Array, run: Callable, missing := Callable()) -> Dictionary:
	return {
		"id": id, "title": title, "limit": limit, "needs": needs, "run": run,
		"missing": missing if missing.is_valid() else func() -> String: return "",
	}


# --- What the game does not have yet ---


func _no_feature(node_name: String, what: String) -> String:
	# In the start menu nobody can tell.
	var world: Node = player.hands.world
	return "" if world == null or world.has_node(node_name) else NOT_YET + what


## The sluice is there, but only a calm guardian opens the way to it.
func _no_sluice() -> String:
	return _no_feature("Guardian", "the guardian, who opens the way to the sluice")


func _not_saved() -> String:
	return "" if player.order.is_saved else "not tried, because 'save' is not done"


# --- Shorthand ---


func _fact(key: StringName, otherwise: Variant = false) -> Variant:
	return player.hands.main.session.world_state.get_fact(key, otherwise)


func _party() -> Array[CreatureInstance]:
	return player.hands.main.session.party


func _levels() -> String:
	return ", ".join(_party().map(
		func(creature: CreatureInstance) -> String: return "%s %d" % [creature.nickname, creature.level]
	))


func _friend(species: Array[StringName]) -> CreatureInstance:
	for creature in _party():
		if creature.definition.id in species:
			return creature
	return null


## The picture that a feature shows for somebody.
func _person(node_name: String) -> Vector2:
	var feature: Node = player.hands.world.get_node(node_name)
	for kind: String in ["AnimatedSprite2D", "Sprite2D"]:
		for sprite: Node2D in feature.find_children("*", kind, true, false):
			if sprite.is_visible_in_tree():
				return sprite.global_position
	return feature.global_position


func _on_first_turn(foe: CreatureInstance) -> void:
	for creature: CreatureInstance in [foe, player.mind.mine()]:
		if not _met.has(creature.definition.id):
			_met[creature.definition.id] = true
			if creature == foe:
				await player.take("battle-" + creature.definition.id)
	if player.mind._kind() != "wild":
		await player.take("begins")
	await player.look_for_cut_text()


# --- Wild creatures ---


func _wild(species: StringName) -> VisibleCreature:
	for creature: VisibleCreature in player.hands.world._creatures:
		if creature.creature_id() == species and creature.can_battle() and creature.spawn.roams:
			return creature
	return null


## Go up to a wild creature the way it wants it and battle it. Returns the battle,
## or nothing if there was none.
func _battle_with(creature: VisibleCreature, wanted: BattleMind.Goal) -> Dictionary:
	var hands = player.hands
	var count: int = player.battles.size()
	var friends: int = _friend_count()
	goal = wanted
	# Whoever has come over is asked about first, and whoever is much too strong; a friend is
	# won over by hand.
	if wanted == BattleMind.Goal.BEFRIEND:
		hands.answers.append("Offer a ")
	hands.answers.append("Battle it")
	for attempt in 6:
		if hands.is_late() or not creature.can_battle():
			break
		if creature.behavior == "wary" and creature.behavior_rules.state != CreatureBehavior.State.SETTLED:
			# Come into its sight, then stand still until it trusts.
			if not await hands.walk_to(creature.feet(), 230.0, creature) and creature.is_away:
				break
			await hands.until(
				func() -> bool: return creature.behavior_rules.state == CreatureBehavior.State.SETTLED or not hands.is_free(), 3.0
			)
		# Somebody else may stand nearer and answer instead. Then come closer.
		if await hands.walk_to(creature.feet(), 60.0 - attempt % 3 * 15.0, creature):
			var is_marked: bool = hands.sees_mark()
			await hands.press(KEY_F)
			var has_begun: bool = await hands.until(func() -> bool: return not hands.is_free(), 0.5)
			# One that charges in this moment has not answered the key, and needs no mark.
			var has_attacked := creature.behavior_rules != null and creature.behavior_rules.event == CreatureBehavior.Event.ATTACKED
			if has_begun and not is_marked and not has_attacked:
				await hands.on_unmarked.call()
		await hands.finish_talking(300.0)
		if player.battles.size() > count or _friend_count() > friends:
			break
		# Somebody else stood nearer and answered. Lead it back to where it lives.
		if creature.spawn.home.has_area():
			await hands.walk_to(creature.spawn.home.get_center(), 60.0)
	hands.answers.erase("Offer a ")
	hands.answers.erase("Battle it")
	goal = BattleMind.Goal.WIN
	return player.battles[-1] if player.battles.size() > count else {}


func _friend_count() -> int:
	var session: GameSession = player.hands.main.session
	return session.party.size() + session.sanctuary.size()


## Wait for a creature to come back, in the quiet of the town.
func _await_wild(species: StringName, seconds := 120.0) -> VisibleCreature:
	if _wild(species) == null:
		await player.hands.walk_to(Vector2(820, 640))
		await player.hands.until(func() -> bool: return _wild(species) != null, seconds)
	return _wild(species)


## Befriend one of a species. It may take more than one try.
func _befriend(species: StringName, name: String) -> String:
	for attempt in 5:
		var creature := await _await_wild(species)
		if creature == null:
			return "no wild %s comes" % species
		if not await _rest_if_weak():
			return "cannot get to the clinic"
		player.hands.names = [name] if not name.is_empty() else []
		var friends := _friend_count()
		await _battle_with(creature, BattleMind.Goal.BEFRIEND)
		player.hands.names = []
		if _friend_count() > friends:
			return ""
		if player.hands.is_late():
			break
	return "%s did not become a friend" % species


func _rest_if_weak() -> bool:
	var leader := _party()[0]
	if leader.current_hp >= leader.max_hp() * 0.6 and not leader.is_fainted():
		return true
	return await _rest()


func _rest() -> bool:
	var hands = player.hands
	if not hands.main.session.needs_care():
		return true
	if not await _ask_doctor():
		return false
	await hands.finish_talking()
	return not hands.main.session.needs_care()


## Go to the doctor in the clinic and talk. True once an answer comes.
func _ask_doctor() -> bool:
	var hands = player.hands
	if not await hands.walk_to(ClinicInside.at(BEFORE_DESK), 12.0):
		return false
	await hands.press(KEY_F)
	return await hands.until(func() -> bool: return not hands.is_free(), 1.0)


## Battle whatever wild creature is there until `check` is true. Prefers kinds it
## has not met, and leaves alone those that would make a better friend: nobody is
## befriended here. Returns the number of battles, or -1.
func _train_until(check: Callable) -> int:
	var hands = player.hands
	var count := 0
	var in_vain := 0
	while not check.call():
		if count >= MOST_TRAINING or in_vain >= 5 or hands.is_late():
			return -1
		if not await _rest_if_weak():
			return -1
		var found: VisibleCreature
		for creature: VisibleCreature in hands.world._creatures:
			if not creature.can_battle() or not creature.spawn.roams or ExplorationWorld.is_at_farms(creature.position):
				continue
			if found == null or (not _met.has(creature.creature_id()) and _met.has(found.creature_id())):
				found = creature
		if found == null:
			await hands.walk_to(Vector2(820, 640))
			await hands.wait(5.0)
			continue
		if (await _battle_with(found, BattleMind.Goal.WIN)).is_empty():
			in_vain += 1
		else:
			in_vain = 0
			count += 1
	return count


# --- Menus ---


func _open_party() -> bool:
	if player.hands.screen() == &"party":
		return true
	await player.hands.press(KEY_P)
	if not await player.hands.until(func() -> bool: return player.hands.screen() == &"party", 1.0):
		return false
	await player.look_for_cut_text()
	return true


## Open the party screen with this friend chosen.
func _choose_friend(friend: CreatureInstance) -> bool:
	if not await _open_party():
		return false
	var card: Control = player.hands.main.party_screen._cards[_party().find(friend)]
	return await player.hands.push(card)


func _push(text: String) -> bool:
	var button: Button = player.hands.button_with(player.hands.main.party_screen, text)
	if button == null or not await player.hands.push(button):
		return false
	await player.look_for_cut_text()
	return true


func _close_menus() -> bool:
	return await player.hands.finish_talking(10.0)


func _let_lead(friend: CreatureInstance) -> bool:
	if _party()[0] == friend:
		return true
	if not await _choose_friend(friend) or not await _push("ORDER"):
		return false
	if not await player.hands.push(player.hands.main.party_screen._cards[0]):
		return false
	await _close_menus()
	return _party()[0] == friend


# --- The steps ---


func _begin_in_menu() -> String:
	await player.look_for_cut_text()
	await player.take()
	return await _start_game("New Game")


## Press a button in the start menu and wait for the world.
func _start_game(text: String) -> String:
	var hands = player.hands
	var tree: SceneTree = hands.tree
	var button: Button = hands.button_with(tree.current_scene, text)
	if button == null or not await hands.push(button):
		return "cannot press %s in the start menu" % text
	if not await hands.until(func() -> bool: return tree.current_scene is Main and tree.current_scene.is_node_ready()):
		return "%s does not start the game" % text
	hands.enter(tree.current_scene)
	return ""


func _name_familiar() -> String:
	var hands = player.hands
	hands.names = [FAMILIAR_NAME]
	await player.take("opening")
	while not hands.is_late() and hands.screen() != &"naming" and not hands.is_free():
		if hands.screen() == &"busy":
			await hands.frame()
		else:
			await hands.answer()
	if hands.screen() == &"naming":
		await player.take("naming")
	if not await hands.finish_talking():
		return "the opening scene does not end"
	var given: String = _fact(&"familiar_name", "")
	return "" if given == FAMILIAR_NAME else "the familiar is called '%s', not '%s'" % [given, FAMILIAR_NAME]


func _befriend_mossling() -> String:
	var problem := await _befriend(&"mossling", FRIEND_NAME)
	if not problem.is_empty():
		return problem
	return "" if _friend([&"mossling"]) != null else "Mossling is not in the party"


func _name_friend() -> String:
	var friend := _friend([&"mossling"])
	if friend.nickname != FRIEND_NAME:
		player.hands.names = [FRIEND_NAME]
		if not await _choose_friend(friend) or not await _push("NAME"):
			return "cannot find where to name it"
		while player.hands.screen() == &"asking":
			await player.hands.answer()
	if not await _choose_friend(friend):
		return "the party screen does not open"
	await player.take()
	return "" if friend.nickname == FRIEND_NAME else "it is called '%s'" % friend.nickname


func _dress() -> String:
	var friend := _friend([&"mossling"])
	var screen: Control = player.hands.main.party_screen
	for point in 2:
		if not await _choose_friend(friend) or not await _push("OUTFIT"):
			return "cannot open the outfit"
		if not await player.hands.push(screen._rows[point]):
			return "cannot choose what to change"
		await player.look_for_cut_text()
		if not await player.hands.push(screen._rows[0]):
			return "cannot choose something to wear"
		if friend.cosmetics.size() == point + 1:
			await player.take(["head", "neck"][point])
		await _close_menus()
	remark = "wears %s" % ", ".join(friend.cosmetics.values())
	return "" if friend.cosmetics.size() == 2 else "it wears %s" % friend.cosmetics


func _look_through_satchel() -> String:
	var hands = player.hands
	var satchel: Control = hands.main.inventory
	await hands.press(KEY_TAB)
	if not await hands.until(func() -> bool: return hands.screen() == &"satchel", 1.0):
		return "the satchel does not open"
	await hands.press(KEY_S)
	if not satchel._status_label.text.begins_with("Sorted"):
		return "nothing is sorted"
	for category in InventoryScreen.CATEGORIES:
		await hands.wait(0.2)
		await player.look_for_cut_text()
		await player.take(InventoryItemDefinition.category_name(category).to_lower().replace(" ", "-"))
		await hands.press(KEY_E)
	for category in InventoryScreen.CATEGORIES:
		var ids: Array = satchel._visible_entries.map(func(entry: Variant) -> StringName: return entry.definition.id)
		if ItemUse.COMPASS in ids:
			await hands.push(satchel._item_buttons[ids.find(ItemUse.COMPASS)])
			await hands.push(satchel._action_button)
			break
		await hands.press(KEY_E)
	if not satchel._status_label.text.contains("needle"):
		return "the compass does not answer: %s" % satchel._status_label.text
	await player.take("used")
	await hands.press(KEY_ESCAPE)
	return "" if await hands.until(hands.is_free, 1.0) else "the satchel does not close"


## Walking, the interact key and the satchel have been used by now.
func _use_every_key() -> String:
	var hands = player.hands
	var line: KeyLine = hands.main.prompt
	await hands.wait(0.2)
	await player.take("some-left")
	var before := line.text
	if not await _open_party():
		return "the party does not open"
	await _close_menus()
	await hands.press(KEY_ESCAPE)
	if not await hands.until(func() -> bool: return hands.main.pause.visible, 1.0):
		return "the pause menu does not open"
	if not await hands.push(hands.button_with(hands.main.pause, "Resume")):
		return "cannot press Resume"
	await hands.wait(0.2)
	await player.take("gone")
	remark = "before: %s" % " ".join(before.split(" ", false)).replace("\n", " ")
	return "" if not line.visible else "the line still says '%s'" % line.text


func _read_journal() -> String:
	var problem := await _open_journal()
	if not problem.is_empty():
		return problem
	var hands = player.hands
	var screen: Control = hands.main.journal
	var species := FieldJournal.pages()
	for page: int in screen.page_count():
		if species[screen._page].id == &"mossling":
			break
		await hands.press(KEY_E)
	await hands.wait(0.4)
	await player.look_for_cut_text()
	await player.take()
	if screen._leaf.visible != hands.main.session.journal.is_full(&"mossling"):
		return "the leaf does not belong there"
	# It ate from the hand, so what a battle teaches comes with the first one beside it.
	if not hands.main.session.journal.has_watched(&"mossling") or not hands.main.session.journal.has_befriended(&"mossling"):
		return "the page of Mossling does not tell of the friendship"
	await _close_menus()
	return ""


## Out of the satchel, as a player finds it.
func _open_journal() -> String:
	var hands = player.hands
	var satchel: Control = hands.main.inventory
	await hands.press(KEY_TAB)
	if not await hands.until(func() -> bool: return hands.screen() == &"satchel", 1.0):
		return "the satchel does not open"
	for pocket in satchel.CATEGORIES.size():
		if satchel._visible_entries.any(func(entry: InventoryEntry) -> bool: return entry.definition.id == FieldJournal.ITEM):
			break
		await hands.press(KEY_E)
	for index: int in satchel._visible_entries.size():
		if satchel._visible_entries[index].definition.id == FieldJournal.ITEM:
			await hands.focus_on(satchel._item_buttons[index])
	await hands.push(satchel._action_button)
	return "" if await hands.until(func() -> bool: return hands.screen() == &"journal", 1.0) else "the journal does not open"


func _have_two_fit() -> String:
	var fit := func() -> int:
		return _party().filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()
	if fit.call() < 2 and not await _rest():
		return "cannot rest"
	if not await _open_party():
		return "the party screen does not open"
	await player.take()
	return "" if fit.call() >= 2 else "only %d can battle" % fit.call()


func _get_hurt_and_heal() -> String:
	var session: GameSession = player.hands.main.session
	if await _train_hurt() < 0:
		return "nobody was hurt"
	await player.take("hurt")
	var before := _party().map(func(creature: CreatureInstance) -> int: return creature.current_hp)
	var hands = player.hands
	if not await _ask_doctor():
		return "the doctor does not answer"
	await hands.wait(0.4)
	await player.take("doctor")
	await hands.finish_talking()
	if session.needs_care():
		return "somebody is still hurt"
	var after := _party().map(func(creature: CreatureInstance) -> int: return creature.current_hp)
	return "" if after != before else "nothing changed"


## One battle after the other without a rest, until somebody is hurt.
func _train_hurt() -> int:
	return await _train_until(func() -> bool: return player.hands.main.session.needs_care())


func _see_clinic_room() -> String:
	var hands = player.hands
	if not await hands.walk_to(ClinicInside.at(ClinicInside.BY_FRONT_DOOR), 24.0):
		return "cannot get into the clinic"
	await player.take("room")
	if not await hands.walk_to(ClinicInside.at(BEFORE_SHELTER), 12.0):
		return "cannot get to the shelter in the sanctuary"
	await player.take("sanctuary")
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return hands.screen() == &"party", 2.0):
		return "the shelter does not open the party"
	await player.look_for_cut_text()
	await player.take("shelter")
	await _close_menus()
	if not await hands.walk_to(hands.world.CLINIC_DOOR + Vector2(0, 60), 24.0):
		return "cannot get out again"
	return ""


func _free_pool() -> String:
	var hands = player.hands
	var pool: Node2D = hands.world.get_node("Pool")
	await hands.walk_to(pool.global_position + Vector2(144, 330), 24.0)
	_before[POOL] = _small(await player.see())
	await player.take("choked")
	for index: int in pool.SNAGS.size():
		var snag: Dictionary = pool.SNAGS[index]
		var middle: Vector2 = pool.global_position + snag.place + snag.texture.get_size() * hands.world.PIXEL / 2
		if not await hands.walk_to(middle, pool.SNAG_REACH - 6.0):
			return "cannot get near the %s" % snag.name
		for attempt in 3:
			await hands.press(KEY_F)
			# It takes two seconds of standing still.
			await hands.until(func() -> bool: return not hands.is_free(), pool.WORK_SECONDS + 1.0)
			if _fact(pool.SNAGS_CLEARED, 0) > index:
				break
			await hands.finish_talking()
		if _fact(pool.SNAGS_CLEARED, 0) != index + 1:
			return "the %s does not come loose" % snag.name
		if index < pool.SNAGS.size() - 1:
			await hands.finish_talking()
	await player.take("free")
	return ""


func _befriend_brackenewt() -> String:
	var count: int = player.battles.size()
	player.hands.answers = ["Another name"]
	player.hands.names = [NEWT_NAME]
	if not await player.hands.finish_talking():
		return "the talk at the pool does not end"
	var friend := _friend([&"brackenewt"])
	if friend == null:
		return "Brackenewt is not in the party"
	if player.battles.size() != count:
		return "there was a battle"
	if friend.nickname != NEWT_NAME:
		return "it is called '%s'" % friend.nickname
	if not await _choose_friend(friend):
		return "the party screen does not open"
	await player.take()
	return ""


func _learn_move() -> String:
	var known := {}
	for creature in _party():
		known[creature] = creature.known_moves.size()
	if not await _let_lead(_friend([&"mossling", &"mossbarrow"])):
		return "cannot change who leads"
	var learner := func() -> CreatureInstance:
		for creature: CreatureInstance in known:
			if creature.known_moves.size() > known[creature]:
				return creature
		return null
	var levels := _levels()
	var count := await _train_until(func() -> bool: return learner.call() != null)
	remark = "%d battles, %s to %s" % [count, levels, _levels()]
	if learner.call() == null:
		return "nobody learned a move in %d battles" % (count if count >= 0 else MOST_TRAINING)
	if not await _choose_friend(learner.call()) or not await _push("MOVES"):
		return "cannot see the moves"
	await player.take()
	return ""


func _evolve() -> String:
	player.hands.answers = ["Become a"]
	var friend := _friend([&"mossling", &"mossbarrow"])
	if not await _let_lead(friend):
		return "cannot change who leads"
	var levels := _levels()
	var count := await _train_until(func() -> bool: return friend.definition.id == &"mossbarrow")
	if count < 0:
		return "it is level %d and has not evolved" % friend.level
	remark = "%d battles, %s to %s" % [count, levels, _levels()]
	if friend.nickname != FRIEND_NAME:
		return "it lost its name and is called '%s'" % friend.nickname
	if not await _choose_friend(friend):
		return "the party screen does not open"
	await player.take()
	return ""


func _use_four_moves() -> String:
	var mind = player.mind
	mind.techniques_used.clear()
	mind.instincts_used.clear()
	mind.healed_by_moves = 0
	_wants_healing_picture = true
	_wants_techniques_picture = true
	# Mossling's own Instinct heals.
	if not await _let_lead(_friend([&"mossling", &"mossbarrow"])):
		return "cannot change who leads"
	var has_all := func() -> bool:
		return mind.techniques_used.size() >= 3 and not mind.instincts_used.is_empty() and mind.healed_by_moves > 0
	await _train_until(has_all)
	_wants_healing_picture = false
	_wants_techniques_picture = false
	remark = "used %s; Instincts %s; %d HP healed by moves" % [
		", ".join(mind.techniques_used.keys()), ", ".join(mind.instincts_used.keys()), mind.healed_by_moves
	]
	return "" if has_all.call() else remark


func _meet_six_species() -> String:
	var known := func() -> Dictionary:
		var result := _met.duplicate()
		for creature in _party():
			result[creature.definition.id] = true
		return result
	for species: StringName in [&"cindervole", &"srmimilghel", &"gloamoth"]:
		if known.call().has(species):
			continue
		var creature := await _await_wild(species)
		if creature == null or not await _rest_if_weak():
			return "cannot meet %s" % species
		await _battle_with(creature, BattleMind.Goal.WIN)
	var names: Array = known.call().keys()
	var affinities := {}
	for id: StringName in names:
		for affinity in ContentCatalog.creature(id).affinities():
			affinities[affinity] = true
	if not await _open_party():
		return "the party screen does not open"
	await player.take()
	remark = "%s; affinities %s" % [", ".join(names), ", ".join(affinities.keys())]
	return "" if names.size() >= SPECIES_WANTED and affinities.size() >= AFFINITIES_WANTED else "only " + remark


## Nothing is saved by hand here. Whoever closes a window does not think of it either.
func _walk_on() -> String:
	if not await player.hands.walk_to(Vector2(700, 520), 24.0) or not await player.hands.walk_to(Vector2(1014, 590), 24.0):
		return "cannot walk on"
	await player.take()
	return ""


## Only the last steps of a walk may be missing, and the time they took.
func _see_nothing_is_lost() -> String:
	var problem := await _start_game("Continue")
	if not problem.is_empty():
		return problem
	var now: Dictionary = JSON.parse_string(player.state())
	var then: Dictionary = JSON.parse_string(player.order.state)
	var at := _place_in(now)
	var was_at := _place_in(then)
	var seconds: float = _seconds_in(then) - _seconds_in(now)
	await player.hands.finish_talking()
	await player.take()
	remark = "%d units and %d s of the last walk are missing" % [at.distance_to(was_at), seconds]
	if seconds > WALK_SECONDS or at.distance_to(was_at) > WALK_SECONDS * player.hands.world.player.movement_speed:
		return remark
	# The game went on for a moment before it was closed, so there may be new facts.
	for fact: String in then.world:
		if not fact in ["clock_day", "clock_seconds"] and now.world.get(fact) != then.world[fact]:
			return "%s changed from %s to %s" % [fact, then.world[fact], now.world.get(fact)]
	for key: String in then:
		if key != "world" and key != "player" and now.get(key) != then[key]:
			return "%s changed from %s to %s" % [key, then[key], now.get(key)]
	return ""


func _place_in(save: Dictionary) -> Vector2:
	return Vector2(save.player.position[0], save.player.position[1])


func _seconds_in(save: Dictionary) -> float:
	return save.world.clock_day * WorldClock.DAY_SECONDS + save.world.clock_seconds


func _see_the_night() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	if not await hands.walk_to(ClinicInside.at(BESIDE_BED), 6.0):
		return "cannot get to the bed"
	hands.answers = ["In the evening"]
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return not hands.is_free(), 1.0):
		return "the bed does not answer"
	await player.take("bed")
	await hands.finish_talking()
	if clock.part() != WorldClock.Part.EVENING:
		return "it is not evening after sleeping"
	if not await hands.walk_to(Vector2(560, 480), 24.0):
		return "cannot get into the town"
	await hands.wait(1.5)
	await player.take("evening")
	if not await hands.until(func() -> bool: return clock.is_night() and clock.seconds > 600.0, 400.0):
		return "the night does not come"
	await player.take()
	return ""


## Whoever is out there then, in the forest.
func _meet_in_the_rain() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	if not await _rest():
		return "cannot rest"
	# Nobody stands in the forest for a whole day until it rains: they sleep in between.
	if clock.seconds > clock.shower().y - 60.0:
		var slept := await life._sleep("In the morning")
		if not slept.is_empty():
			return slept
	if clock.part() == WorldClock.Part.MORNING and clock.shower().x > WorldClock.start_of(WorldClock.Part.EVENING):
		var slept := await life._sleep("In the evening")
		if not slept.is_empty():
			return slept
	if not await hands.walk_to(Vector2(1180, 600), 24.0):
		return "cannot get into the forest"
	if not await hands.until(func() -> bool: return clock.downpour() > 0.9, 1100.0):
		return "it does not rain"
	await player.take()
	var count: int = player.battles.size()
	if not await _practice():
		return "nobody is out in the rain"
	remark = "%s, %s" % [player.battles[count].foes[0], player.battles[count].result]
	return ""


func _learn_glow() -> String:
	var hands = player.hands
	var familiar: Node = hands.world.get_node("Familiar")
	if not await hands.walk_to(familiar.FERNS.get_center(), 12.0):
		return "cannot get to the ferns"
	await hands.wait(familiar.WATCH_TIME * 0.7)
	await player.take("watching")
	await hands.until(func() -> bool: return _fact(&"adaptation_glow"), familiar.WATCH_TIME)
	await player.take("learned")
	await hands.finish_talking()
	return "" if _fact(&"adaptation_glow") == true else "nothing was learned"


func _fill_party() -> String:
	# Without wild creatures nobody can be trained, so this comes late.
	for species: StringName in [&"cindervole", &"srmimilghel", &"gloamoth"]:
		if _party().size() >= GameSession.MAX_PARTY_SIZE:
			break
		var problem := await _befriend(species, "")
		if not problem.is_empty():
			return problem
	if not await _open_party():
		return "the party screen does not open"
	await player.take()
	return "" if _party().size() == GameSession.MAX_PARTY_SIZE else "only %d in the party" % _party().size()


## Talk to somebody who then battles, and train between the tries.
func _overcome(node_name: String, reach: float, fact: StringName, answer: String) -> String:
	var hands = player.hands
	for attempt in 4:
		if not await _rest():
			return "cannot rest"
		var levels := _levels()
		hands.answers = [answer, "Become a"]
		if not await hands.use(_person(node_name), reach):
			return "%s does not answer" % node_name
		await player.take("meeting")
		await hands.finish_talking(900.0)
		if _fact(fact) == true:
			await player.take()
			return ""
		var battles_so_far: int = player.battles.size()
		await player.find("battle %d against the %s is not won, with %s" % [attempt + 1, node_name.to_lower(), levels])
		await _train_until(func() -> bool: return player.battles.size() >= battles_so_far + 4)
	return "lost 4 times"


func _beat_corin() -> String:
	return await _overcome("Rival", 72.0, &"rival_beaten", "Yes")


# --- Where the hints lead ---


func _hint() -> StringName:
	var session: GameSession = player.hands.main.session
	return StoryGuide.step(session.party, session.world_state)


func _leads_to(step: StringName) -> bool:
	return _hint() == step


## Do what the hint says until `is_there`. Only the sensible player also goes to the
## doctor unasked.
func _follow_hints(is_there: Callable) -> String:
	var is_careless: bool = player.mind.is_careless
	var battles_before: int = player.battles.size()
	var in_vain := 0
	var hint := _hint()
	while not is_there.call():
		if player.hands.is_late() or in_vain >= MOST_IN_VAIN:
			return "the hint '%s' leads to nothing" % hint
		hint = _hint()
		var count: int = player.battles.size()
		if not is_careless and not (await _rest_if_weak()):
			return "cannot get to the clinic"
		var problem := await _do_what_it_says(hint)
		await player.hands.finish_talking()
		in_vain = in_vain + 1 if not problem.is_empty() or (count == player.battles.size() and hint == _hint()) else 0
	var here: Array = player.battles.slice(battles_before)
	remark = "%d battles, %d lost; %s" % [
		here.size(), here.filter(func(battle: Dictionary) -> bool: return battle.result == "lost").size(), _levels()
	]
	return ""


func _do_what_it_says(hint: StringName) -> String:
	match hint:
		StoryGuide.FIRST_FRIEND, StoryGuide.MORE_FRIENDS:
			return await _seek(StoryGuide.next_friend(player.hands.main.session.world_state).id)
		StoryGuide.PRACTICE:
			return "" if await _practice() else "nobody to practice with"
		StoryGuide.TWO_FIT, StoryGuide.REST:
			return "" if await _rest() else "cannot rest"
		StoryGuide.POOL:
			return await _free_pool()
		StoryGuide.LESSON:
			return await _learn_glow()
		StoryGuide.RIVAL:
			return await _face("Rival", 72.0, &"rival_beaten", "Yes")
		StoryGuide.HOLLOW:
			return await _face("Guardian", 126.0, &"guardian_calmed", "Stand before it")
	return "nothing to do for '%s'" % hint


## Look for the friend that the hint speaks of.
func _seek(spawn_id: StringName) -> String:
	var found: VisibleCreature
	for creature: VisibleCreature in player.hands.world._creatures:
		if creature.spawn.id == spawn_id:
			found = creature
	if not found.can_battle():
		await player.hands.walk_to(Vector2(820, 640))
		if not await player.hands.until(func() -> bool: return found.can_battle(), 120.0):
			return "%s does not come" % spawn_id
	var friends := _friend_count()
	var battle := await _battle_with(found, BattleMind.Goal.BEFRIEND)
	return "" if not battle.is_empty() or _friend_count() > friends else "cannot get near %s" % spawn_id


## Battle whoever is nearest.
func _practice() -> bool:
	var hands = player.hands
	var nearest: VisibleCreature
	for creature: VisibleCreature in hands.world._creatures:
		if not creature.can_battle() or not creature.spawn.roams or ExplorationWorld.is_at_farms(creature.position):
			continue
		var here: Vector2 = hands.world.player.position
		if nearest == null or creature.feet().distance_to(here) < nearest.feet().distance_to(here):
			nearest = creature
	if nearest == null:
		await hands.walk_to(Vector2(820, 640))
		await hands.wait(5.0)
		return false
	player.hands.answers = ["Become a"] if not player.mind.is_careless else []
	return not (await _battle_with(nearest, BattleMind.Goal.WIN)).is_empty()


func _face(node_name: String, reach: float, fact: StringName, answer: String) -> String:
	var hands = player.hands
	if not player.mind.is_careless and not await _rest():
		return "cannot rest"
	var levels := _levels()
	hands.answers = [answer] if player.mind.is_careless else [answer, "Become a"]
	if not await hands.use(_person(node_name), reach):
		return "%s does not answer" % node_name
	await player.take("meeting")
	await hands.finish_talking(900.0)
	if _fact(fact) != true:
		await player.find("the hint led to the %s too early, with %s" % [node_name.to_lower(), levels])
	return ""


func _enter_hollow() -> String:
	var hands = player.hands
	if not await hands.walk_to(Vector2(2160, 510), 24.0):
		return "cannot get into the Hollow"
	await player.take()
	return ""


func _calm_antlermoth() -> String:
	return await _overcome("Guardian", 126.0, &"guardian_calmed", "Stand before it")


func _decide(goes_to: String) -> String:
	var hands = player.hands
	if hands.main == null:
		var problem := await _start_game("Continue")
		if not problem.is_empty():
			return problem
	var sluice: Node = hands.world.get_node("Sluice")
	# To begin again from here with the other answer.
	player.report({"before_decision": FileAccess.get_file_as_string(player.save_path)})
	hands.answers = ["To the town" if goes_to == TOWN else "Back to the pool"]
	if not await hands.use(sluice.FEET, sluice.REACH):
		return "the sluice does not answer"
	while not hands.is_late() and hands.screen() == &"line":
		await hands.answer()
	await player.take("question")
	await hands.finish_talking()
	await player.take("decided")
	var decided: String = str(_fact(&"water_goes_to", ""))
	return "" if decided == goes_to else "the water goes to '%s'" % decided


## Read what a place says and take a picture there. `goes_to` is empty before the
## decision; after it the words and the picture must have changed.
func _look(place: Vector2, reach: float, spot: Vector2, id: String, goes_to: String) -> String:
	var hands = player.hands
	if not await hands.walk_to(spot, 24.0):
		return "cannot get to the %s" % id
	# The camera glides after the player.
	await hands.wait(1.5)
	var now: Image = await player.see()
	await player.take()
	if goes_to.is_empty():
		_before[id] = _small(now)
	elif _before.has(id):
		var changed := _difference(_before[id], _small(now))
		if changed < 0.01:
			return "only %.1f%% of the picture has changed" % (changed * 100)
	if not await hands.use(place, reach):
		return "nobody tells about the %s" % id
	var later := {"town": {TOWN: "The wheel has not stopped", POOL: "Closed."}, "pool": {TOWN: "The mud has cracked", POOL: "Clear water"}}
	var fits := func(line: String) -> bool: return goes_to.is_empty() or later[id][goes_to] in line or "biscuit" in line
	var words := ""
	var is_told := false
	# From behind a door they first speak of the weather or the hour.
	while hands.screen() == &"line" and not hands.is_late():
		var line: String = hands.visible_words()
		words += line
		if not is_told and fits.call(line):
			is_told = true
			await player.take("words")
		await hands.answer()
	await hands.finish_talking()
	if not is_told:
		await player.take("words")
		return "the words do not fit: %s" % words
	return ""


func _look_at_town(goes_to: String) -> String:
	var town: Node = player.hands.world.get_node("TownWater")
	# At night or in the rain the mill keeper is somewhere else, so go near before asking where.
	if not await player.hands.walk_to(town.MILL_DOOR + Vector2(-40, 100), 40.0):
		return "cannot get to the mill"
	var place: Vector2 = town.place_of(town.KEEPER) if goes_to != POOL else town.MILL_DOOR
	return await _look(place, town.REACH, place + Vector2(-40, 100), "town", goes_to)


func _look_at_pool(goes_to: String) -> String:
	var water: Node = player.hands.world.get_node("PoolWater")
	var spot: Vector2 = player.hands.world.get_node("Pool").global_position + Vector2(144, 330)
	return await _look(water.TRACKS_MIDDLE, water.REACH, spot, "pool", goes_to)


## Enough to compare, and small enough to be carried over a restart.
func _small(image: Image) -> Image:
	var small: Image = image.duplicate()
	small.resize(ceili(image.get_width() / 4.0), ceili(image.get_height() / 4.0), Image.INTERPOLATE_NEAREST)
	small.convert(Image.FORMAT_RGB8)
	return small


## The part of the pixels that differ clearly.
func _difference(first: Image, second: Image) -> float:
	var different := 0
	var looked := 0
	for y in first.get_height():
		for x in first.get_width():
			var left := first.get_pixel(x, y)
			var right := second.get_pixel(x, y)
			looked += 1
			if absf(left.r - right.r) + absf(left.g - right.g) + absf(left.b - right.b) > 0.15:
				different += 1
	return float(different) / looked


# --- The tracks ---


func _learn_to_track() -> String:
	var hands = player.hands
	var middle := Footprints.MOSS.get_center().x
	if not await hands.walk_to(Vector2(middle, Footprints.MOSS.position.y - 12), 12.0):
		return "cannot get to the moss"
	if not await hands.walk_to(Vector2(middle, Footprints.MOSS.end.y - 24), 12.0):
		return "cannot walk over the moss"
	await hands.wait(4.0)
	await player.take("watching")
	await hands.until(func() -> bool: return _fact(&"adaptation_track"), 20.0)
	await player.take("learned")
	await hands.finish_talking()
	return "" if _fact(&"adaptation_track") == true else "nothing was learned"


## In the morning, when the tracks of the night are fresh.
func _follow_tracks() -> String:
	var hands = player.hands
	var tracking: Node = hands.world.get_node("Tracking")
	var familiar: Node = hands.world.get_node("Familiar")
	for attempt in 4:
		var clock: WorldClock = hands.main.session.clock
		if not await hands.until(func() -> bool: return clock.seconds < 200.0 and not clock.is_raining(), 800.0):
			return "no morning comes"
		if not await hands.walk_to(Vector2(1848, 800), 12.0) or not await hands.walk_to(Vector2(1854, 760), 8.0):
			return "cannot get to the prints before the Hollow"
		if not await hands.until(tracking.is_following, 4.0):
			continue
		await player.take("nose-down")
		while tracking.is_following() and not hands.is_late():
			await hands.walk_to(familiar.companion.position, 60.0)
			await hands.frame()
		await player.take("the-end")
		await hands.finish_talking()
		if _fact(Shelter.OPEN) == true:
			return ""
	return "the tracks led nowhere"


func _visit_shelter() -> String:
	var hands = player.hands
	if not await hands.walk_to(Shelter.DOOR + Vector2(0, -12), 8.0):
		return "cannot get to the bushes"
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return GladeInside.has_place(hands.world.player.position), 4.0):
		return "there is no way in"
	await hands.finish_talking()
	for walk in 5:
		hands._hold(Vector2.DOWN)
		await hands.wait(0.5)
		hands.let_go()
		await hands.wait(1.3)
	await player.take("asleep")
	await hands.until(func() -> bool: return _fact(Shelter.WATCHED), 20.0)
	await player.take()
	await hands.finish_talking()
	if not _fact(Shelter.WATCHED):
		return "it did not stay asleep"
	hands._hold(Vector2.UP)
	await hands.until(func() -> bool: return not GladeInside.has_place(hands.world.player.position), 6.0)
	hands.let_go()
	await hands.wait(0.5)
	return "" if hands.main.session.journal.has_sheltered(Shelter.SPECIES) else "the journal does not have it"


# --- The ice pond ---


func _is_at_pond() -> bool:
	return PondInside.has_place(player.hands.world.player.position)


func _walk_to_pond() -> String:
	var hands = player.hands
	if not await hands.use(Pond.SIGN, 54.0):
		return "the sign to the pond says nothing"
	await player.take("the-sign")
	await hands.finish_talking()
	if not await hands.walk_to(PondInside.DOOR, 8.0):
		return "cannot get to the track of the sledges"
	hands._hold(Vector2.DOWN)
	await hands.until(_is_at_pond, 4.0)
	hands.let_go()
	if not _is_at_pond():
		return "the track leads nowhere"
	await hands.until(func() -> bool: return not hands.is_free(), 2.0)
	await player.take()
	await hands.finish_talking()
	return "" if _fact(Pond.FOUND) == true else "nobody says where this is"


func _learn_to_swim() -> String:
	var hands = player.hands
	if not await hands.walk_to(PondInside.at(Vector2(224, 146)), 8.0):
		return "cannot get to the end of the jetty"
	await hands.press(KEY_F)
	await player.take("no-way-over")
	await hands.finish_talking()
	await hands.wait(4.0)
	await player.take("somebody-comes")
	await hands.until(func() -> bool: return _fact(Familiar.SWIM_FACT), 40.0)
	await player.take("learned")
	await hands.finish_talking()
	return "" if _fact(Familiar.SWIM_FACT) == true else "nothing was learned"


func _cross_pond() -> String:
	var hands = player.hands
	if not await hands.walk_to(PondInside.at(Vector2(224, 146)), 8.0):
		return "cannot get to the end of the jetty"
	await hands.press(KEY_F)
	await hands.wait(2.0)
	await player.take("the-line")
	if not await hands.until(func() -> bool: return _fact(Pond.LINE_ACROSS), 20.0):
		return "the line does not get across"
	hands._hold(Vector2.DOWN)
	await hands.wait(4.0)
	await player.take("on-the-raft")
	var is_over: bool = await hands.until(func() -> bool:
		return PondInside.is_in(hands.world.player.position, PondInside.FAR_BANK.grow(-6)), 20.0)
	hands.let_go()
	await player.take()
	return "" if is_over else "the raft does not get across"


func _look_over_there() -> String:
	var hands = player.hands
	if not await hands.walk_to(PondInside.at(Vector2(160, 322)), 8.0):
		return "cannot get to the hollows"
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return not hands.is_free(), 1.0):
		return "the hollows tell nothing"
	await player.take("hollows")
	await hands.finish_talking()
	if not await hands.walk_to(PondInside.at(Vector2(318, 296)), 8.0):
		return "cannot get to the stone"
	await hands.press(KEY_F)
	await player.take("the-stone")
	await hands.finish_talking()
	return "" if _fact(Pond.STONE_READ) == true else "the stone tells nothing"


func _watch_ferry() -> String:
	var hands = player.hands
	if not await hands.until(func() -> bool: return _fact(Pond.FERRY_SEEN), 860.0):
		return "nobody is taken over"
	await player.take()
	await hands.finish_talking()
	return "" if hands.main.session.journal.has_seen_hour(Pond.SPECIES, "ferries") else "the journal does not have it"


func _come_back_over() -> String:
	var hands = player.hands
	if not await hands.walk_to(PondInside.at(Vector2(224, 294)), 8.0):
		return "cannot get back to the raft"
	hands._hold(Vector2.UP)
	# In the evening somebody may be under way, and then the raft waits.
	var pond: PondInside = hands.world.get_node("Pond")._pond
	await hands.until(func() -> bool: return pond.raft < PondInside.WAY_ACROSS / 3.0, 15.0)
	await player.take("the-familiar-swims")
	await hands.until(func() -> bool: return not _is_at_pond(), 20.0)
	hands.let_go()
	await hands.wait(0.5)
	await player.take()
	return "" if not _is_at_pond() else "there is no way back"


# --- The old graves ---


func _is_at_graves() -> bool:
	return FenInside.has_place(player.hands.world.player.position)


func _walk_to_graves() -> String:
	var hands = player.hands
	if not await hands.use(Fen.SIGN, 54.0):
		return "the stone in the forest says nothing"
	await player.take("the sign")
	await hands.finish_talking()
	if not await hands.walk_to(FenInside.DOOR, 8.0):
		return "cannot get to the gap in the trees"
	hands._hold(Vector2.UP)
	await hands.until(_is_at_graves, 4.0)
	hands.let_go()
	if not _is_at_graves():
		return "the gap leads nowhere"
	await hands.until(func() -> bool: return not hands.is_free(), 2.0)
	await player.take()
	await hands.finish_talking()
	return "" if _fact(Fen.FOUND) == true else "nobody says where this is"


## In the evening, because by day nobody goes over the fen and the player would only stand there.
func _walk_to_graves_at_dusk() -> String:
	var slept := await life._sleep("In the evening")
	return slept if not slept.is_empty() else await _walk_to_graves()


func _learn_to_show() -> String:
	var hands = player.hands
	if not await hands.walk_to(FenInside.at(Vector2(268, 418)), 8.0):
		return "cannot get to the end of the row"
	await hands.wait(10.0)
	await player.take("it counts")
	await hands.until(func() -> bool: return _fact(Familiar.REVEAL_FACT), 60.0)
	await player.take("the seventh")
	await hands.finish_talking()
	return "" if _fact(Familiar.REVEAL_FACT) == true else "nothing was learned"


func _lay_seventh_stone() -> String:
	var hands = player.hands
	hands.answers = ["Lay the stone"]
	await hands.press(KEY_F)
	await player.take("the question")
	await hands.finish_talking()
	await player.take()
	return "" if _fact(Fen.STONE_LAID) == true else "there is no stone to lay"


func _go_over_fen() -> String:
	var hands = player.hands
	if not await hands.walk_to(FenInside.at(Vector2(300, 366)), 8.0):
		return "cannot get to the edge of the fen"
	# At dusk she is there already, and has said it on the way to the edge.
	var walk: FenWalk = hands.world.get_node("Fen")._fen.walk
	if not await hands.until(func() -> bool: return not hands.is_free() or walk.is_under_way, 800.0):
		return "nobody comes"
	await player.take("she comes")
	await hands.finish_talking()
	await _follow_her(FenWalk.Bank.FAR)
	await player.take()
	await hands.finish_talking()
	return "" if _fact(Fen.CROSSED) == true else "the moss does not lead over"


## Only a little ahead of oneself on her way, so that nobody cuts a corner.
func _follow_her(bank: FenWalk.Bank) -> void:
	var hands = player.hands
	var walk: FenWalk = hands.world.get_node("Fen")._fen.walk
	var has_looked := false
	while not hands.is_late():
		var place := FenInside.inside(hands.world.player.position)
		if walk.from == bank and not walk.is_under_way and FenInside.bank_at(hands.world.player.position) == bank:
			break
		if not hands.is_free():
			break
		var ahead := 14.0 if bank == FenWalk.Bank.FAR else -14.0
		hands._hold(hands._direction(FenInside.at(FenWalk.place_at(FenWalk.nearest(place) + ahead)) - hands.world.player.position, 4.0))
		await hands.frame()
		if not has_looked and absf(walk.walked - FenWalk.length() / 2.0) < 10.0:
			has_looked = true
			hands.let_go()
			await player.take("on the way")
	hands.let_go()


func _read_far_stone() -> String:
	var hands = player.hands
	if not await hands.walk_to(FenInside.at(Vector2(306, 84)), 8.0):
		return "cannot get to the stone"
	await hands.press(KEY_F)
	await player.take()
	await hands.finish_talking()
	return "" if _fact(Fen.STONE_READ) == true else "the stone tells nothing"


func _come_back_over_fen() -> String:
	var hands = player.hands
	if not await hands.walk_to(FenInside.at(Vector2(250, 96)), 8.0):
		return "cannot get back to the edge"
	await _follow_her(FenWalk.Bank.NEAR)
	if not await hands.walk_to(FenInside.at(FenInside.BY_WAY_IN), 8.0):
		return "nobody brings the player back"
	hands._hold(Vector2.DOWN)
	await hands.until(func() -> bool: return not _is_at_graves(), 5.0)
	hands.let_go()
	await hands.wait(0.5)
	await player.take()
	return "" if not _is_at_graves() else "there is no way back"


func _see_wader_at_dusk() -> String:
	if player.hands.main.session.clock.part() == WorldClock.Part.MORNING:
		var slept := await life._sleep("In the evening")
		if not slept.is_empty():
			return slept
	return await _see_wader()


func _see_wader() -> String:
	var hands = player.hands
	if not await hands.walk_to(SpiritSights.AT_MILL + Vector2(-60, 126), 12.0):
		return "cannot get to the wheel"
	await player.take("it sits down beside nobody")
	if not await hands.until(func() -> bool: return not hands.is_free(), 60.0):
		return "nobody is there"
	await player.take()
	await hands.finish_talking()
	return "" if hands.main.session.journal.has_seen_spirit(SpiritSights.WADER) else "the journal does not have it"


func _read_about_spirits() -> String:
	var problem := await _open_journal()
	if not problem.is_empty():
		return problem
	# Back past the first page is the last.
	var screen: Control = player.hands.main.journal
	for page: int in screen.page_count():
		if screen._page == screen.page_count() - 1:
			break
		await player.hands.press(KEY_Q)
	await player.hands.wait(0.4)
	await player.look_for_cut_text()
	await player.take()
	await _close_menus()
	return "" if screen._name.text == "Who was here before" else "the last page is '%s'" % screen._name.text


# --- The farms ---


func _is_at_farms() -> bool:
	return ExplorationWorld.is_at_farms(player.hands.world.player.position)


func _walk_to_farms() -> String:
	var hands = player.hands
	if not await hands.use(Farms.TOWN_SIGNPOST, 72.0):
		return "the signpost in the town says nothing"
	await player.take("signpost")
	await hands.finish_talking()
	if not await hands.walk_to(FarmsLayout.at(Vector2(1100, 290)), 24.0):
		return "cannot get to the farms"
	await player.take()
	return "" if _is_at_farms() and _fact(FarmsLayout.FOUND) else "the game does not know that the player is there"


func _hear_farm_folk() -> String:
	for id: String in FarmFolk.PEOPLE:
		if not await _use_person(player.hands.world.get_node("FarmFolk"), id, FarmFolk.REACH):
			return "the %s does not answer" % id
		await player.take(id)
		await player.hands.finish_talking()
	return ""


func _wait_for_galewit() -> String:
	var hands = player.hands
	hands.answers = ["Another name"]
	hands.names = ["Reed"]
	if not await hands.walk_to(NestWatch.NEST + Vector2(260, 100), 24.0):
		return "cannot get near the nest"
	await player.take("leads-away")
	if not await hands.until(func() -> bool: return not hands.is_free(), 60.0):
		return "it does not come"
	await player.take("joins")
	await hands.finish_talking()
	return "" if _friend([&"galewit"]) != null else "Galewit is not in the party"


func _befriend_at_farms(species: StringName) -> String:
	for attempt in 6:
		var creature := await _await_at_farms(species)
		if creature == null:
			return "no wild %s comes" % species
		player.hands.answers = ["Become a"]
		var friends := _friend_count()
		await _battle_with(creature, BattleMind.Goal.BEFRIEND)
		if _friend_count() > friends:
			return "" if _friend([species]) != null else "%s is not in the party" % species
		if player.hands.is_late():
			break
	return "%s did not become a friend" % species


func _meet_at_farms(species: StringName) -> String:
	var creature := await _await_at_farms(species)
	if creature == null:
		return "no wild %s comes" % species
	player.hands.answers = ["Become a"]
	var battle := await _battle_with(creature, BattleMind.Goal.WIN)
	remark = "" if battle.is_empty() else "the battle was %s" % battle.result
	return "cannot get near it" if battle.is_empty() else ""


## Rested, and with this creature in its place.
func _await_at_farms(species: StringName) -> VisibleCreature:
	if _party().any(func(creature: CreatureInstance) -> bool: return creature.current_hp < creature.max_hp() * 0.7):
		await _use_hay()
	if _wild(species) == null:
		await player.hands.walk_to(FarmsLayout.at(Vector2(1100, 290)), 24.0)
		await player.hands.until(func() -> bool: return _wild(species) != null, 120.0)
	return _wild(species)


func _use_hay() -> bool:
	player.hands.answers = ["Sleep in the hay"]
	if not await player.hands.use(FarmsLayout.at(Farms.HAY), Farms.REACH):
		return false
	await player.hands.finish_talking()
	return not player.hands.main.session.needs_care()


func _find_landmarks() -> String:
	var found: PackedStringArray = []
	for place: Dictionary in Landmarks.PLACES:
		var at := FarmsLayout.at(place.place)
		for attempt in 3:
			if _fact(place.fact):
				break
			if not await player.hands.use(at, place.reach):
				return "%s does not answer" % place.name
			if _fact(place.fact):
				await player.take(String(place.fact).trim_prefix("landmark_"))
			await player.hands.finish_talking(300.0)
		if not _fact(place.fact):
			return "%s is not found" % place.name
		found.append(place.name)
	remark = ", ".join(found)
	return ""


func _sleep_in_hay() -> String:
	if not player.hands.main.session.needs_care():
		# Nobody is tired, so make somebody tired.
		await _meet_at_farms(&"lambcap" if _wild(&"lambcap") != null else &"ringram")
	if not player.hands.main.session.needs_care():
		return "nobody is tired"
	return "" if await _use_hay() else "the hay does not heal"


func _walk_back() -> String:
	if not await player.hands.walk_to(Vector2(430, 500), 24.0):
		return "cannot get back to the town"
	return ""


func _go_there_again() -> String:
	if not await player.hands.walk_to(FarmsLayout.at(Vector2(1040, 280)), 24.0):
		return "cannot get to the farms again"
	return "" if _is_at_farms() else "the player is not at the farms"


# --- The old path ---


func _go_on_to_farms() -> String:
	if player.hands.main == null:
		var problem := await _start_game("Continue")
		if not problem.is_empty():
			return problem
		await player.hands.finish_talking()
	if not await player.hands.walk_to(FarmsLayout.at(Vector2(1100, 290)), 24.0):
		return "cannot get to the farms"
	return "" if _is_at_farms() else "the player is not at the farms"


func _hear_both_sides() -> String:
	var problem := await _hear_farm_folk()
	if not problem.is_empty():
		return problem
	return "" if PathDecision.is_heard(player.hands.main.session.world_state) else "nobody counts as heard"


## The bank from the north, the gate or the field, and the stall in Brassleaf, in the light of
## the day. After the answer the way through must be as it says.
func _look_along_the_path(goes: String) -> String:
	var hands = player.hands
	var stands_open := goes in [PathDecision.THROUGH, PathDecision.LANE]
	for spot: Array in [["bank", Vector2(560, 340)], ["field", Vector2(566, 494)]]:
		if not await hands.walk_to(FarmsLayout.at(spot[1]), 12.0):
			return "cannot get to the %s" % spot[0]
		await hands.wait(1.5)
		await player.take(spot[0])
	if not await hands.walk_to(FarmsLayout.at(Vector2(484, 340)), 6.0):
		return "cannot get to the old path"
	var started: int = hands.frames
	if not await hands.walk_to(FarmsLayout.at(Vector2(484, 484)), 6.0):
		return "cannot get behind the bank"
	var seconds: float = (hands.frames - started) * hands.FRAME
	if stands_open != (seconds < 5.0):
		return "the way through the bank takes %.0f s" % seconds
	if not await hands.use(BreadStall.FEET, BreadStall.REACH):
		return "the bread stall says nothing"
	await hands.wait(1.0)
	await player.take("stall")
	var words: String = hands.visible_words()
	await hands.finish_talking()
	if not BreadStall.LINES[goes][0] in words:
		return "the stall does not fit: %s" % words
	remark = "behind the bank after %.0f s" % seconds
	return ""


func _watch_herd() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	# They come once more at the very end of the night, and whoever is late for that waits
	# for the morning, when the hay leads to the next dusk.
	if clock.seconds > WorldClock.start_of(WorldClock.Part.NIGHT) + 150.0:
		await hands.until(func() -> bool: return clock.part() == WorldClock.Part.MORNING, 100.0)
	if clock.part() == WorldClock.Part.MORNING:
		hands.answers = [Farms.HAY_WAIT]
		if not await hands.use(FarmsLayout.at(Farms.HAY), Farms.REACH):
			return "the hay does not answer"
		await hands.finish_talking()
	if clock.part() == WorldClock.Part.MORNING:
		return "it is not dusk"
	if not await hands.walk_to(FarmsLayout.at(Vector2(590, 330)), 12.0):
		return "cannot get near the old path"
	return await _see_herd(PathDecision.UNDECIDED, PathDecision.HERD_SEEN)


## Stand still until they come and are told of.
func _see_herd(goes: String, fact: StringName) -> String:
	var hands = player.hands
	if _fact(fact):
		# They came by while the player had something else to do there, and that is told
		# only once. Then it is enough to see them again.
		var first: Node2D = hands.world.get_node("Herd")._animals[0]
		if not await hands.until(func() -> bool: return first.visible and WorldArt.is_near_view(first, first.global_position, -100.0), 200.0):
			return "the herd does not come again"
		await player.take()
		remark = "told of before, and seen again now"
		return ""
	if not await hands.until(func() -> bool: return not hands.is_free(), 200.0):
		return "the herd does not come"
	await player.take()
	var words: String = hands.visible_words()
	await hands.finish_talking()
	if not Herd.SEEN[goes][0] in words:
		return "something else is told: %s" % words
	return "" if _fact(fact) else "nobody has seen the herd"


func _work_for_lane() -> String:
	var hands = player.hands
	hands.answers = [FarmFolk.PROPS_ANSWERS[1]]
	for part: StringName in OldPath.LOADS:
		hands.answers.append(OldPath.LOADS[part].yes)
	for id: String in ["farmhand", "orchardist"]:
		if not await _use_person(hands.world.get_node("FarmFolk"), id, FarmFolk.REACH):
			return "the %s does not answer" % id
		await player.take(id)
		await hands.finish_talking()
	for part: StringName in OldPath.LOADS:
		if not await hands.use(FarmsLayout.at(OldPath.LOADS[part].place), OldPath.REACH):
			return "%s does not answer" % OldPath.LOADS[part].name
		await player.take(part)
		await hands.finish_talking()
	return "" if PathDecision.has_lane_parts(hands.main.session.world_state) else "something is missing for the lane"


func _decide_path(goes: String) -> String:
	var hands = player.hands
	hands.answers = [OldPath.OPTIONS[goes], OldPath.CONFIRM[goes][1]]
	if not await hands.use(FarmsLayout.at(OldPath.GATE), OldPath.REACH):
		return "the gate does not answer"
	while not hands.is_late() and hands.screen() == &"line":
		await hands.answer()
	await player.take("question")
	await hands.finish_talking()
	await player.take("decided")
	# An arch and hedges have come and gone.
	hands.finder.forget()
	var decided := PathDecision.made(hands.main.session.world_state)
	return "" if decided == goes else "it is '%s'" % decided


func _watch_herd_after(goes: String) -> String:
	return await _see_herd(goes, PathDecision.HERD_SEEN_AGAIN)


func _hear_farms_after(goes: String) -> String:
	for id: String in FarmFolk.PEOPLE:
		if not await _use_person(player.hands.world.get_node("FarmFolk"), id, FarmFolk.REACH):
			return "nobody answers beside the %s" % id
		# Where nobody stands any more the familiar answers.
		var words := await _read_to_the_end(id)
		# Whoever is disappointed says nothing at first, see Remembrance, and talks the next time.
		if FarmFolk.AFTER[id].has(goes) and not FarmFolk.AFTER[id][goes][0] in words and await _use_person(player.hands.world.get_node("FarmFolk"), id, FarmFolk.REACH):
			words = await _read_to_the_end(id)
		var is_here := words.contains(FarmFolk.PEOPLE[id].name)
		if is_here != FarmFolk.AFTER[id].has(goes):
			return "the %s is %s" % [id, "still here" if is_here else "not here"]
		if is_here and not FarmFolk.AFTER[id][goes][0] in words:
			return "the %s says nothing about it: %s" % [id, words]
	return ""


func _hear_town_after(goes: String) -> String:
	var town: Node = player.hands.world.get_node("TownWater")
	for id: String in town.PEOPLE:
		if not await _use_person(town, id, town.REACH):
			return "the %s does not answer" % id
		var words := await _read_to_the_end(id)
		# Whoever has something for a friend gives it first, and talks the next time. So does
		# whoever keeps silent the first time, and somebody nearer may answer in between.
		for attempt in 2:
			if town.PATH_LINES[id][goes] in words or not await _use_person(town, id, town.REACH):
				break
			words = await _read_to_the_end(id)
		if not town.PATH_LINES[id][goes] in words:
			return "the %s says nothing about it: %s" % [id, words]
	return ""


## People go in at dusk and out of the rain, and may have left before one is there.
func _use_person(folk: Node, id: StringName, reach: float) -> bool:
	for attempt in 4:
		if not await player.hands.use(folk.place_of(id), reach):
			continue
		if folk.place_of(id).distance_to(player.hands.world.player.position) <= reach:
			return true
		await player.hands.finish_talking()
	return false


## All that is said, with a picture of the last line.
func _read_to_the_end(picture: String) -> String:
	var hands = player.hands
	var words := ""
	while hands.screen() == &"line" and not hands.is_late():
		words += hands.visible_words()
		await player.take(picture)
		await hands.answer()
	return words


## Won or lost, the one whom the answer has brought is there.
func _battle_corin_again(goes: String) -> String:
	var hands = player.hands
	if not await _rest():
		return "cannot rest"
	var count: int = player.battles.size()
	hands.answers = [Rival.ANSWERS[1], "Become a"]
	if not await _talk_to_corin():
		return "Corin does not answer"
	if player.battles.size() == count:
		return "there was no battle"
	# After a defeat this leads out of the clinic, where the game would save another place.
	if not await hands.walk_to(Vector2(430, 500), 24.0):
		return "cannot walk on after the battle"
	var newcomer := ContentCatalog.encounter(Rival.ENCOUNTERS_AGAIN[goes]).creatures[0].species
	newcomer = ContentCatalog.creature(newcomer).species_name
	var battle: Dictionary = player.battles[-1]
	remark = "%s, against %s" % [battle.result, ", ".join(battle.foes)]
	return "" if ", ".join(battle.foes).contains(newcomer) else "without %s: %s" % [newcomer, remark]


## Walk up to Corin and talk to him until it is over, with `hands.answers` to his questions.
## Below him lies the burrow, which answers from farther away. So from above first.
func _talk_to_corin() -> bool:
	var hands = player.hands
	var answers: PackedStringArray = hands.answers
	var corin := _person("Rival")
	for side: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP, Vector2.LEFT]:
		hands.answers = answers
		var spot := corin + side * Rival.REACH * 0.5
		if hands.finder.is_solid(spot) or not await hands.walk_to(spot, 8.0):
			continue
		if not await hands.until(hands.sees_mark, 0.2):
			continue
		await hands.press(KEY_F)
		if not await hands.until(func() -> bool: return not hands.is_free(), 0.5):
			continue
		# Somebody else may have come over first, such as a creature that wants a treat.
		if hands.main.dialogue.visible and hands.main.dialogue._speaker.text != Rival.SPEAKER:
			await hands.finish_talking()
			continue
		await player.take("meeting")
		_heard = await _hear_out(1800.0)
		return true
	return false


## Every line and question until the player is free again, battles included.
func _hear_out(seconds: float) -> String:
	var hands = player.hands
	var words := ""
	var end: int = hands.frames + roundi(seconds * 60.0)
	while hands.frames < end and not hands.is_late():
		match hands.screen():
			&"world":
				await hands.wait(0.1)
				if hands.is_free():
					return words
			&"battle":
				await hands.on_battle.call()
			&"busy":
				await hands.frame()
			&"line", &"choice":
				var line: String = hands.visible_words()
				words += line + " "
				for moment: String in PICTURED_WORDS:
					if line.contains(PICTURED_WORDS[moment]):
						await player.take(moment)
				await hands.answer()
			_:
				await hands.answer()
	return words


func _hear_full_match_asked() -> String:
	var hands = player.hands
	if hands.main == null:
		var problem := await _start_game("Continue")
		if not problem.is_empty():
			return problem
		await hands.finish_talking()
	if not FullMatch.is_open(hands.main.session.world_state):
		return "the three decisions are not made"
	# The last answer may have been given at the farms.
	if not await hands.walk_to(Vector2(430, 500), 24.0):
		return "cannot walk into Brassleaf"
	if not await _rest():
		return "cannot rest"
	var count: int = player.battles.size()
	hands.answers = [FullMatch.ANSWERS[0]]
	if not await _talk_to_corin():
		return "Corin does not answer"
	if player.battles.size() > count:
		return "a battle began after not today"
	if not _heard.contains("A full match, Corin's"):
		return "he does not ask for a full match: " + _heard
	var asked := _heard.find("A full match")
	remark = _heard.substr(asked, _heard.find("?", asked) + 1 - asked)
	return "" if _heard.contains(FullMatch.NOT_TODAY[0]) else "not today is no answer: " + _heard


func _hear_once_a_day() -> String:
	var hands = player.hands
	var count: int = player.battles.size()
	hands.answers = [FullMatch.ANSWERS[1]]
	if not await _talk_to_corin():
		return "Corin does not answer"
	if player.battles.size() > count or _heard.contains("A full match"):
		return "he asks twice in a day: " + _heard
	return "" if _heard.contains(FullMatch.TODAY[0]) else "he says nothing of tomorrow: " + _heard


## All against all. The first and the last change of places in it are pictures, and so is
## what he says and gives after a win. A loss is an answer too: he asks again another day.
func _play_full_match() -> String:
	var hands = player.hands
	var session: GameSession = hands.main.session
	var mind = player.mind
	var watching: Callable = mind.on_line
	var switches := {"count": 0, "last": null, "words": ""}
	mind.on_line = func() -> void:
		await watching.call()
		var words: String = hands.main.battle._label_of(hands.main.battle._message).text
		if words.ends_with(" comes in fresh."):
			switches.count += 1
			switches.words = words
			if switches.count == 1:
				await player.take("first-switch")
			else:
				switches.last = await player.see()
	mind.most_turns = FULL_MATCH_TURNS
	var count: int = player.battles.size()
	var problem := await _sleep_until_morning()
	if problem.is_empty() and not await _rest():
		problem = "cannot rest"
	if problem.is_empty():
		hands.answers = [FullMatch.ANSWERS[1]]
		if not await _talk_to_corin():
			problem = "Corin does not answer"
		elif player.battles.size() == count:
			problem = "there was no battle: " + _heard
	mind.on_line = watching
	mind.most_turns = BattleMind.MOST_TURNS
	if switches.last != null:
		player.show_picture("last-switch", switches.last)
	var fought: Array = player.battles.filter(func(battle: Dictionary) -> bool: return battle.step == "full_match")
	remark = "; ".join(fought.map(func(battle: Dictionary) -> String:
		return "%s in %d turns and %d s, %d against %s" % [battle.result, battle.turns, battle.seconds, _party().size(), ", ".join(battle.foes)]
	)) + "; %d changes of places by choice, the last: %s" % [switches.count, switches.words]
	if not problem.is_empty():
		return problem
	if fought.is_empty() or not fought[-1].result in ["won", "lost"]:
		return "the full match has no end: " + remark
	# Lost: from the clinic, where the game would save another place. He asks again another day.
	if not FullMatch.is_won(session.world_state) and not await hands.walk_to(Vector2(430, 500), 24.0):
		return "cannot walk on after the battle"
	if switches.count == 0:
		return "nobody changed places: " + remark
	if not FullMatch.is_won(session.world_state):
		return ""
	if not _heard.contains(FullMatch.valley_line(session.world_state)) or not _heard.contains(FullMatch.GIVES):
		return "nothing said about the valley after it: " + _heard
	return "" if session.inventory.find_entry(FullMatch.GIFT) != null else "no gift in the satchel"


## Sleep in the clinic until the next morning.
func _sleep_until_morning() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	var day := clock.day
	if not await hands.walk_to(ClinicInside.at(BESIDE_BED), 6.0):
		return "cannot get to the bed"
	hands.answers = ["In the morning"]
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return not hands.is_free(), 1.0):
		return "the bed does not answer"
	await hands.finish_talking()
	if clock.day == day:
		return "it is the same day after sleeping"
	return "" if await hands.walk_to(Vector2(430, 500), 24.0) else "cannot walk out of the clinic"


# --- The end ---


func _save() -> String:
	var hands = player.hands
	await hands.press(KEY_ESCAPE)
	if not await hands.until(func() -> bool: return hands.main.pause.visible, 1.0):
		return "the pause menu does not open"
	await player.look_for_cut_text()
	await player.take("pause")
	var button: Button = hands.button_with(hands.main.pause, "Save")
	var before: String = player.state()
	if button == null or not await hands.push(button):
		return "cannot press Save in the pause menu"
	if not await hands.until(func() -> bool: return hands.tree.current_scene is StartMenu):
		return "saving does not lead to the start menu"
	player.leave_game(before)
	await hands.wait(0.3)
	await player.look_for_cut_text()
	await player.take("start-menu")
	var written: Variant = JSON.parse_string(FileAccess.get_file_as_string(player.save_path))
	return "" if written == JSON.parse_string(before) else "the save is not the game as it was"


func _see_all_is_kept() -> String:
	var problem := await _start_game("Continue")
	if not problem.is_empty():
		return problem
	await player.hands.finish_talking()
	await player.take("world")
	var now: Dictionary = JSON.parse_string(player.state())
	var then: Dictionary = JSON.parse_string(player.order.state)
	for key: String in then:
		if now.get(key) != then[key]:
			return "%s changed from %s to %s" % [key, then[key], now.get(key)]
	if not await _open_party():
		return "the party screen does not open"
	await player.take("party")
	return ""
