class_name FullMatch
extends RefCounted
## Once the water, the old path and the caps in the Hollow are decided, Corin comes back from his
## travels and asks for a full match: as many as the player has, at least four and at most six.
## His party is what the story made of him. The old path brought him a new friend; his two old
## friends have both grown on his travels, and the one who grew with the water comes later; the
## Hollow sent him one more. Rules without nodes; rival.gd says it all.
##
## "Not today" is a good answer: he asks again on another day, and so he does after a loss.
## Until the player has answered, or while the match is not over, nothing is noted: whoever
## closes the game then is asked again at once.

const WON := &"full_match_won"
## The day on which the player last said "Not today" or lost, so that he asks only once in it.
const ASKED_DAY := &"full_match_asked_day"
## The gift: his spare pair. It is worn, and changes nothing in a battle.
const GIFT := &"railway_spectacles"

const FEWEST := 4
const MOST := SaveData.MAX_PARTY_SIZE
## He has travelled meanwhile, so none of his comes below this level, and but for NEWER none
## below the player's own, see level_against().
const LOWEST_LEVEL := 10
## The two who joined him last, by the old path and by the Hollow, have had less time to grow
## with him: so many levels below the others, but never below LOWEST_LEVEL.
const NEWER := 1

## Who comes after the three whom the old path brought: by the water, first the one who did not
## grow with it, then the one who did.
const BY_WATER := {
	WaterDecision.TOWN: [[&"mirewarden", "Plumb"], [&"kilnvole", "Clinker"]],
	WaterDecision.POOL: [[&"kilnvole", "Clinker"], [&"mirewarden", "Plumb"]],
}
## And last, whom the Hollow sent him. Where nobody picks, the young moths under the caps grow
## up, and one of them followed him.
const BY_HOLLOW := {
	HollowDecision.LIGHT: [&"tarrier", "Tallow"],
	HollowDecision.LEFT: [&"gloamoth", "Thimble"],
	HollowDecision.SLEEP: [&"lambcap", "Nod"],
}

## When he comes back and asks. His friends are named in the second line.
const BACK := "I have been up the line, as far as the rails go, and back again. I have seen three valleys, and none of them is like ours."
const ASK := "%s. All of mine against all of yours, for once. Would you?"
## His and the player's, also when the player has fewer than his fewest.
const QUESTION := "A full match, Corin's %s against your %s?"
const NUMBERS := {1: "one", 2: "two", 3: "three", 4: "four", 5: "five", 6: "six"}
const ANSWERS: PackedStringArray = ["Not today", "Yes, all of them"]
const NOT_TODAY: PackedStringArray = ["Not today, then. I am here tomorrow, and the day after."]
## When the player has already said no or lost today.
const TODAY: PackedStringArray = ["Tomorrow, perhaps. Mine have walked far enough for one day."]
## What he says about what both have done to the valley, after he has lost.
const WATER_WORDS := {
	WaterDecision.TOWN: "Brassleaf drinks",
	WaterDecision.POOL: "the pool is full",
}
const PATH_WORDS := {
	PathDecision.THROUGH: "the herd goes through its arch",
	PathDecision.AROUND: "the herd goes round the barley",
	PathDecision.LANE: "the herd walks its lane",
}
const HOLLOW_WORDS := {
	HollowDecision.LIGHT: "and the lanterns burn in the Hollow",
	HollowDecision.LEFT: "and nobody picks in the Hollow",
	HollowDecision.SLEEP: "and the caps are cut while it sleeps",
}
const VALLEY := "%s, %s, %s. We did that, the two of us, and nobody else will draw it the way it was."
const GIVES := "He takes his spare pair of railway spectacles from his coat and holds them out to you."
const AFTER: PackedStringArray = ["Wear them on a hot day. Everything looks like after rain."]
## Later, whenever he is met.
const WON_LINES: PackedStringArray = ["I put the match on the map, too. It takes up a whole corner."]


## All three are decided.
static func is_open(world_state: WorldState) -> bool:
	return (
		WaterDecision.made(world_state) != WaterDecision.UNDECIDED
		and PathDecision.made(world_state) != PathDecision.UNDECIDED
		and HollowDecision.made(world_state) != HollowDecision.UNDECIDED
	)


static func is_won(world_state: WorldState) -> bool:
	return bool(world_state.get_fact(WON))


## He asks when it is open, not won, and the player has neither said no nor lost today.
static func asks_today(world_state: WorldState, day: int) -> bool:
	if not is_open(world_state) or is_won(world_state):
		return false
	var asked: Variant = world_state.get_fact(ASKED_DAY, null)
	return typeof(asked) not in [TYPE_INT, TYPE_FLOAT] or int(asked) != day


static func note_asked(world_state: WorldState, day: int) -> void:
	world_state.set_fact(ASKED_DAY, day)


## What he asks: his against the player's who can battle, both named, as "Corin's four
## against your three".
static func question(his: int, fit: int) -> String:
	return QUESTION % [NUMBERS[his], NUMBERS[clampi(fit, 1, MOST)]]


## How many he brings against so many who can battle.
static func size_against(fit: int) -> int:
	return clampi(fit, FEWEST, MOST)


## The level of all of his: the player's, as the fit ones have it on the whole, and never
## below LOWEST_LEVEL.
static func level_against(party: Array[CreatureInstance]) -> int:
	var levels := 0
	var fit := 0
	for creature in party:
		if not creature.is_fainted():
			levels += creature.level
			fit += 1
	return maxi(LOWEST_LEVEL, roundi(float(levels) / maxi(fit, 1)))


## All six, in the order in which they are sent out. Empty while it is not open.
static func lineup(world_state: WorldState) -> Array[EncounterCreature]:
	var creatures: Array[EncounterCreature] = []
	if not is_open(world_state):
		return creatures
	var path := ContentCatalog.encounter(StringName("corin_" + PathDecision.made(world_state)))
	# Those who were with him before lead; the one whom the old path brought comes after them.
	for creature in path.creatures.slice(1) + path.creatures.slice(0, 1):
		creatures.append(_creature(creature.species, creature.given_name))
	for by_water: Array in BY_WATER[WaterDecision.made(world_state)]:
		creatures.append(_creature(by_water[0], by_water[1]))
	var by_hollow: Array = BY_HOLLOW[HollowDecision.made(world_state)]
	creatures.append(_creature(by_hollow[0], by_hollow[1]))
	return creatures


## Whether this one of `lineup()` joined him last: by the old path or by the Hollow.
static func is_newer(index: int) -> bool:
	return index == 2 or index == MOST - 1


## The battle against this party, as he brings it today: an EncounterDefinition of its own, so
## that a defeat in it is remembered apart from the others.
static func encounter(world_state: WorldState, party: Array[CreatureInstance]) -> EncounterDefinition:
	var match_encounter := EncounterDefinition.new()
	match_encounter.id = &"corin_full_match"
	match_encounter.kind = BattleState.Kind.RIVAL
	var fit := party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()
	var level := level_against(party)
	var all := lineup(world_state)
	for index in mini(size_against(fit), all.size()):
		all[index].level = maxi(LOWEST_LEVEL, level - NEWER) if is_newer(index) else level
		match_encounter.creatures.append(all[index])
	return match_encounter


## Whom he names when he asks, as "Furlong, Lantern and Datum".
static func names(match_encounter: EncounterDefinition) -> String:
	var called: PackedStringArray = []
	for creature in match_encounter.creatures:
		called.append(creature.given_name)
	return ", ".join(called.slice(0, called.size() - 1)) + " and " + called[-1]


static func valley_line(world_state: WorldState) -> String:
	var line := VALLEY % [
		WATER_WORDS[WaterDecision.made(world_state)],
		PATH_WORDS[PathDecision.made(world_state)],
		HOLLOW_WORDS[HollowDecision.made(world_state)],
	]
	return line.substr(0, 1).to_upper() + line.substr(1)


static func _creature(species: StringName, given_name: String) -> EncounterCreature:
	var creature := EncounterCreature.new()
	creature.species = species
	creature.given_name = given_name
	creature.level = LOWEST_LEVEL
	return creature
