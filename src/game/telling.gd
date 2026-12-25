class_name Telling
extends RefCounted
## What the storyteller says beside the main story and nobody else has words for: the first
## time at a place, the hours after a decision, and how a battle begins. Only rules and
## words; the feature "teller" and Main show them, and Narration names them. A creature has its
## line in its own data.

## The fact that this game knows of all this. A save without it is from before.
const KNOWN := &"told_beside"
## Each is followed by a place, or by one of BATTLES.
const ARRIVED := "told_place_%s"
const BATTLED := "told_battle_%s"

## Where nothing else says so. The other places have words of their own.
const PLACES: Dictionary[StringName, String] = {
	&"fernwood": "The last lamp is behind you. Something in the ferns has stopped to listen.",
	&"clinic": "It smells of soap and clean straw. Nobody in here has ever been sent away.",
	&"sanctuary": "Behind the clinic the grass is long, and nobody has to get up.",
	&"hollow": "Under these trees it is evening all day. The small light beside you has to do.",
}
## So far inside the Hollow one is under its trees, and not at the edge of it.
const UNDER_TREES := 90.0

## The first evening and the first morning after each decision, by its answer.
const AFTER: Dictionary[String, Dictionary] = {
	"water_town": {
		"evening": "Evening. The mill wheel goes on turning in the dark, and nobody in Brassleaf minds the noise.",
		"morning": "Morning. In Brassleaf they water the beans. At the pool the mud has begun to crack.",
	},
	"water_pool": {
		"evening": "Evening. Something sings at the pool again. In Brassleaf one window stays dark.",
		"morning": "Morning. The reeds stand in water. In Brassleaf the buckets go from door to door.",
	},
	"path_through": {
		"evening": "Evening. The arch in the bank stands open, and the stubble behind it is still empty.",
		"morning": "Morning. There are prints in the stubble, large and small. At the farm the table is too long.",
	},
	"path_around": {
		"evening": "Evening. The cloth moves on its stakes, all the way up to the hill road.",
		"morning": "Morning. The barley stands. Up on the hill road the prints go on, and there are fewer of them.",
	},
	"path_lane": {
		"evening": "Evening. Somebody walks along the ropes with a lamp, and stops at every stake.",
		"morning": "Morning. The ropes have held. Between them the ground is trodden, and nobody has stopped to eat.",
	},
}
## How far each of the two is told: the fact of the decision -> the fact and the name for it.
const DECISIONS: Dictionary[StringName, Array] = {
	WaterDecision.FACT: [&"told_after_water", "water_"], PathDecision.FACT: [&"told_after_path", "path_"],
}
enum After { NOTHING, EVENING_TO_COME, MORNING_TO_COME, DONE }

const WILD := "wild"
const SPENT := "spent"
## Few, because they are heard more often than all the others. The last two come once in a game.
const BATTLES: Dictionary[String, String] = {
	"corin": "Corin folds the map, puts a stone on it, and counts the creatures once more.",
	"guardian": "Four eyes are on you, and none of them blinks. Nothing else in the Hollow moves.",
	WILD: "Something wild has come near enough to count your boots. Neither of you steps back.",
	SPENT: "It is not badly hurt. It only cannot go on, and wants to lie somewhere quiet.",
}


## Call this when a game begins or goes on. Whoever has been everywhere already is not told
## of it now.
static func catch_up(session: GameSession) -> void:
	var facts := session.world_state
	if facts.get_fact(KNOWN):
		return
	facts.set_fact(KNOWN, true)
	if session.familiar.called().is_empty():
		return
	for place in PLACES:
		facts.set_fact(StringName(ARRIVED % place), true)
	for what: String in [WILD, SPENT]:
		facts.set_fact(StringName(BATTLED % what), true)
	# Ampusts sit at the graves only, and the player may have had one from the beginning.
	var unknown: Array[StringName] = []
	if not facts.get_fact(&"graves_found"):
		unknown.append(&"ampust")
	session.journal.forget_first_sights(unknown)


## The words for somebody who has just come here for the first time, or "".
static func arrives(session: GameSession, position: Vector2) -> String:
	var place := place_at(position, session.familiar.glows())
	var fact := StringName(ARRIVED % place)
	if place.is_empty() or session.world_state.get_fact(fact):
		return ""
	session.world_state.set_fact(fact, true)
	return PLACES[place]


## One of PLACES, or &"". Without a light nobody comes far into the Hollow.
static func place_at(position: Vector2, has_light: bool) -> StringName:
	match ClinicInside.area_at(position):
		ClinicInside.Area.ROOM:
			return &"clinic"
		ClinicInside.Area.SANCTUARY:
			return &"sanctuary"
	if not Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE).has_point(position):
		return &""
	if position.x >= ExplorationWorld.HOLLOW_X:
		return &"hollow" if has_light and position.x >= ExplorationWorld.HOLLOW_X + UNDER_TREES else &""
	return &"fernwood" if position.x >= ExplorationWorld.TOWN_EDGE else &""


## `key` is a fact that has just changed.
static func note_decision(facts: WorldState, key: StringName) -> void:
	if DECISIONS.has(key):
		facts.set_fact(DECISIONS[key][0], After.EVENING_TO_COME)


## The words for this part of the day, which has just begun. Whoever sleeps through the
## evening hears of the morning only.
static func turns(facts: WorldState, part: WorldClock.Part) -> PackedStringArray:
	var lines: PackedStringArray = []
	for decision in DECISIONS:
		var fact: StringName = DECISIONS[decision][0]
		var told := int(facts.get_fact(fact, After.NOTHING))
		var after: Dictionary = AFTER.get(DECISIONS[decision][1] + str(facts.get_fact(decision, "")), {})
		if after.is_empty() or told in [After.NOTHING, After.DONE]:
			continue
		if part == WorldClock.Part.EVENING and told == After.EVENING_TO_COME:
			facts.set_fact(fact, After.MORNING_TO_COME)
			lines.append(after.evening)
		elif part == WorldClock.Part.MORNING:
			facts.set_fact(fact, After.DONE)
			lines.append(after.morning)
	return lines


## The words with which this battle begins, or "". A friend of the player's is not wild.
static func battle_begins(session: GameSession, kind: BattleState.Kind, opponent: StringName) -> String:
	match kind:
		BattleState.Kind.RIVAL:
			return BATTLES.corin
		BattleState.Kind.GUARDIAN:
			return BATTLES.guardian
	var fact := StringName(BATTLED % WILD)
	if session.world_state.get_fact(fact) or session.journal.has_befriended(opponent):
		return ""
	session.world_state.set_fact(fact, true)
	return BATTLES[WILD]


## For the first friend in a game that can go on no longer, or "" if that has been told.
static func words_for_spent(facts: WorldState) -> String:
	return "" if facts.get_fact(StringName(BATTLED % SPENT)) else BATTLES[SPENT]


static func note_spent(facts: WorldState) -> void:
	facts.set_fact(StringName(BATTLED % SPENT), true)
