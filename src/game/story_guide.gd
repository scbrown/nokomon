class_name StoryGuide
extends RefCounted
## What the player could try next, as rules without nodes. The party and the
## facts of the world decide the step; nothing about it is saved.
##
## A line hints at a place or a creature. It gives no orders, and before the
## water decision it does not say what is to be decided. The satchel has a single
## row for it, so it is short.
##
## Before the rival and the guardian it leads to friends, practice or the clinic
## for as long as the party would hardly win. Readiness tells that from what the
## party can do, so nobody who is strong enough is sent anywhere else first.

const MEET_FAMILIAR := &"meet_familiar"
const FIRST_FRIEND := &"first_friend"
const TWO_FIT := &"two_fit"
const POOL := &"pool"
const LESSON := &"lesson"
const MORE_FRIENDS := &"more_friends"
const PRACTICE := &"practice"
const REST := &"rest"
const RIVAL := &"rival"
const HOLLOW := &"hollow"
const SLUICE := &"sluice"
const BURROW := &"burrow"
const TUNNEL := &"tunnel"
const FARMS := &"farms"
const LANDMARKS := &"landmarks"
const FREE_PLAY := &"free_play"

## So many friends are company enough; then practice does more. A sixth would also
## bring out one more of the rival's.
const COMPANY := 5

const LINES: Dictionary[StringName, String] = {
	MEET_FAMILIAR: "Something stirs in the cold locomotive by the tracks.",
	FIRST_FRIEND: "Something small and green east of town is curious about you.",
	TWO_FIT: "Two fit friends are safer than one. The clinic is open.",
	POOL: "Two gold eyes watch from a choked pool in east Fernwood.",
	LESSON: "{name} watches the pale moth above the ferns.",
	MORE_FRIENDS: "There are more friends to be made in Fernwood.",
	PRACTICE: "Every meeting in Fernwood makes your friends stronger.",
	REST: "Your friends are tired. The clinic in Brassleaf is open.",
	RIVAL: "Corin Vale waits where the path leaves Brassleaf.",
	HOLLOW: "The Hollow in the east is dark, but {name} glows now.",
	SLUICE: "The Hollow is calm. Its far roots have drawn back.",
	BURROW: "{name} keeps going back to a stony burrow near town.",
	TUNNEL: "{name} sniffs at an old stump among the trees up north.",
	FARMS: "West of Brassleaf the road goes on to the farms.",
	LANDMARKS: "The farms have corners that you have not looked into yet.",
	FREE_PLAY: "Town, forest and farms go on. There is still much to see.",
}
## Where the next friend can be found, by species.
const FRIEND_LINES: Dictionary[StringName, String] = {
	&"mossling": "Something small and green east of town is curious about you.",
	&"srmimilghel": "The ground moves in a clearing by the path through Fernwood.",
	&"cindervole": "Small sooty prints lead into the ferns south of the path.",
	&"gloamoth": "Something pale hunts in the grove north of the ferns.",
}


static func line(party: Array[CreatureInstance], world_state: WorldState) -> String:
	var present := step(party, world_state)
	var text := LINES[present]
	if present == MORE_FRIENDS:
		text = FRIEND_LINES.get(next_friend(world_state).creature, text)
	return text.replace("{name}", WaterDecision.familiar_name(world_state))


static func step(party: Array[CreatureInstance], world_state: WorldState) -> StringName:
	if str(world_state.get_fact(&"familiar_name", "")).is_empty():
		return MEET_FAMILIAR
	if WaterDecision.made(world_state) != WaterDecision.UNDECIDED:
		var left := _digging(world_state)
		return _farms(world_state) if left.is_empty() else left
	# Nobody has to battle on the way to the sluice.
	if world_state.get_fact(&"guardian_calmed"):
		return SLUICE
	if not _has_friend(party, world_state):
		return FIRST_FRIEND
	if party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size() < 2:
		return TWO_FIT
	# Nobody needs the burrow for the story, so before its end the guide speaks of it
	# only to those who have begun there.
	if world_state.get_fact(&"burrow_stones_cleared", 0) > 0 and not _digging(world_state).is_empty():
		return _digging(world_state)
	var rival_beaten: bool = world_state.get_fact(&"rival_beaten")
	# The pool can be left out, so whoever has gone on is not sent back to it.
	if not world_state.get_fact(&"brackenewt_joined") and not rival_beaten:
		return POOL
	if not world_state.get_fact(&"adaptation_glow"):
		return LESSON
	if rival_beaten:
		return _step_before(&"hollow_guardian", HOLLOW, party, world_state)
	return _step_before(&"corin_vale", RIVAL, party, world_state)


## `step_there` once the party is ready for this encounter, or what helps it first.
static func _step_before(
	encounter: StringName, step_there: StringName, party: Array[CreatureInstance], world_state: WorldState
) -> StringName:
	match Readiness.of(party, world_state, ContentCatalog.encounter(encounter)):
		Readiness.READY:
			return step_there
		Readiness.TIRED:
			return REST
	return MORE_FRIENDS if party.size() < COMPANY and next_friend(world_state) != null else PRACTICE


## The wild creature nearest to the town that has not become a friend, or null when
## all have. Those who come after a friend are left out: they are there to practice.
## So are the farms west of the town, which are a detour, and whoever comes only at
## night or in the rain and may not be there.
static func next_friend(world_state: WorldState) -> SpawnDefinition:
	var nearest: SpawnDefinition
	for spawn in ContentCatalog.spawns():
		if not spawn.roams or not spawn.after.is_empty() or world_state.get_fact(spawn.fact()):
			continue
		if ExplorationWorld.is_at_farms(spawn.position) or spawn.comes != SpawnDefinition.Comes.ALWAYS:
			continue
		if nearest == null or spawn.position.x < nearest.position.x:
			nearest = spawn
	return nearest


## What is left of the burrow and the way under the stump, or empty.
static func _digging(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.BURROW_FACT):
		return BURROW
	return &"" if world_state.get_fact(&"den_found") else TUNNEL


## The farms are no part of the story either, so they come last, and the places worth
## finding only for who has been there.
static func _farms(world_state: WorldState) -> StringName:
	if not world_state.get_fact(FarmsLayout.FOUND):
		return FARMS
	var is_found := func(fact: StringName) -> bool: return world_state.get_fact(fact)
	return FREE_PLAY if FarmsLayout.LANDMARKS.all(is_found) else LANDMARKS


## Friends may all be at the sanctuary, so the party alone does not tell.
static func _has_friend(party: Array[CreatureInstance], world_state: WorldState) -> bool:
	if party.size() > 1 or world_state.get_fact(&"brackenewt_joined"):
		return true
	return ContentCatalog.spawns().any(
		func(spawn: SpawnDefinition) -> bool: return world_state.get_fact(spawn.fact())
	)
