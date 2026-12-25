class_name Readiness
extends RefCounted
## Whether a party can take on somebody who waits in the world, as rules without
## nodes. It works out how the blows would be exchanged, from what each creature
## can do now: HP, statistics, equipped techniques and affinities. So a good match
## counts as much as a high level. The guide and the opponents hint with it; it
## never decides whether a battle may begin.

## Good odds, also for a player who strikes with anything.
const READY := &"ready"
## It would be ready after a rest.
const TIRED := &"tired"
const WEAK := &"weak"

## The opponent's blows count for more than their damage. It also gives statuses and
## lowers stages, and whoever changes places is struck without striking back.
const OPPONENT_WEIGHT := 1.5

## Whoever has lost there should come back clearly stronger, by this margin ...
const AFTER_DEFEAT := 15
## ... but nobody is asked for more than this.
const MOST_NEEDED := 75
## A wild creature that would keep so much of its HP is much too strong. That is said before
## a battle with it.
const HOPELESS := -40

## The last margin for each question, because the guide asks in every frame.
static var _known: Dictionary[String, Array] = {}


static func of(party: Array[CreatureInstance], world_state: WorldState, encounter: EncounterDefinition) -> StringName:
	var needed := needed_margin(world_state, encounter)
	if margin_against(encounter, party, false) >= needed:
		return READY
	return TIRED if margin_against(encounter, party, true) >= needed else WEAK


static func needed_margin(world_state: WorldState, encounter: EncounterDefinition) -> int:
	var lost_with: Variant = world_state.get_fact(lost_fact(encounter), null)
	if lost_with == null:
		return encounter.ready_margin
	return clampi(int(lost_with) + AFTER_DEFEAT, encounter.ready_margin, MOST_NEEDED)


## Remember with what margin, as it was before the battle, the player has lost.
static func note_defeat(world_state: WorldState, encounter: EncounterDefinition, margin_before: int) -> void:
	var known: Variant = world_state.get_fact(lost_fact(encounter), null)
	if known == null or int(known) < margin_before:
		world_state.set_fact(lost_fact(encounter), margin_before)


## How many like those in the party would be ready together, or 0 if even `most` would
## not be: then they have to grow stronger.
static func number_needed(
	party: Array[CreatureInstance], world_state: WorldState, encounter: EncounterDefinition, most: int
) -> int:
	var many := party.duplicate()
	while not party.is_empty() and many.size() < most:
		var like := party[many.size() % party.size()]
		var friend := CreatureInstance.new(like.definition, like.level)
		friend.equipped_moves = like.equipped_moves
		many.append(friend)
		if margin(many, encounter.create_party(many.size()), true) >= needed_margin(world_state, encounter):
			return many.size()
	return 0


## An opponent and the first in the party who would faint from a single blow of it even
## when rested, or nothing.
static func one_blow(party: Array[CreatureInstance], opponents: Array[CreatureInstance]) -> Array[CreatureInstance]:
	for opponent in opponents:
		for creature in party:
			if hardest_blow(opponent, creature) >= creature.max_hp():
				return [opponent, creature]
	return []


## Whether the party as it is now would hardly leave a mark on this one.
static func is_hopeless(party: Array[CreatureInstance], opponent: CreatureInstance) -> bool:
	return margin(party, [opponent]) <= HOPELESS


static func lost_fact(encounter: EncounterDefinition) -> StringName:
	return StringName("%s_lost_with" % encounter.id)


## margin() against this encounter, with everybody `rested` or as they are now.
static func margin_against(encounter: EncounterDefinition, party: Array[CreatureInstance], rested: bool) -> int:
	var question := "%s %s" % [encounter.id, rested]
	var state := party.map(func(creature: CreatureInstance) -> Array:
		return [creature.definition.id, creature.level, creature.current_hp, creature.equipped_moves]
	).hash()
	var answer: Array = _known.get(question, [])
	if answer.is_empty() or answer[0] != state:
		var fit := party.size() if rested else party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()
		answer = [state, margin(party, encounter.create_party(fit), rested)]
		_known[question] = answer
	return answer[1]


## How a plain exchange of the hardest blows would end, in percent: the share of
## its HP the party would have left, or, below zero, the share the opponents would.
## They come one after the other; whoever suits best meets them first.
static func margin(party: Array[CreatureInstance], opponents: Array[CreatureInstance], rested := false) -> int:
	var hp_left: Dictionary[CreatureInstance, int] = {}
	var party_hp := 0
	for creature in party:
		hp_left[creature] = creature.max_hp() if rested else creature.current_hp
		party_hp += creature.max_hp()
	var opponents_hp := 0
	var opponents_left := 0
	for opponent in opponents:
		opponents_hp += opponent.max_hp()
		opponents_left += _exchange(hp_left, opponent)
	if opponents_left > 0 or party_hp == 0:
		return -roundi(100.0 * opponents_left / maxi(opponents_hp, 1))
	var left := 0
	for creature in hp_left:
		left += hp_left[creature]
	return roundi(100.0 * left / party_hp)


## One opponent against everybody who can still battle. Returns the HP it keeps.
static func _exchange(hp_left: Dictionary[CreatureInstance, int], opponent: CreatureInstance) -> int:
	var price: Dictionary[CreatureInstance, float] = {}
	for creature in hp_left:
		if hp_left[creature] > 0:
			price[creature] = float(hardest_blow(opponent, creature)) / hardest_blow(creature, opponent) / creature.max_hp()
	var order := price.keys()
	order.sort_custom(func(one: CreatureInstance, other: CreatureInstance) -> bool: return price[one] < price[other])
	var hp := opponent.max_hp()
	for creature: CreatureInstance in order:
		var given := hardest_blow(creature, opponent)
		var taken := roundi(hardest_blow(opponent, creature) * OPPONENT_WEIGHT)
		# On a tie the player's side goes first, as in battle.
		var strikes_first := int(_speed(creature) >= _speed(opponent))
		var needed := ceili(float(hp) / given)
		var possible := ceili(float(hp_left[creature]) / taken) - 1 + strikes_first
		if needed <= possible:
			hp_left[creature] -= (needed - strikes_first) * taken
			return 0
		hp -= possible * given
		hp_left[creature] = 0
	return hp


static func hardest_blow(from: CreatureInstance, to: CreatureInstance) -> int:
	var hardest := 1
	for id in from.equipped_moves:
		var move := ContentCatalog.move(id)
		if not move.is_instinct:
			var effectiveness := BattleRules.effectiveness_against(move.affinity, to.definition)
			hardest = maxi(hardest, BattleRules.technique_damage(move.power, from, to, effectiveness))
	return hardest


static func _speed(creature: CreatureInstance) -> int:
	return creature.definition.speed + creature.level


## The numbers are others now, so every question is new.
static func forget() -> void:
	_known.clear()
