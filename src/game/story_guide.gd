class_name StoryGuide
extends RefCounted
## What the player could try next, as rules without nodes. The party and the
## facts of the world decide the step; nothing about it is saved.
##
## A line names an act and a place, for somebody who does not know the game. It is
## true whoever is there at the moment, and names no level and no key. Before the
## water decision, and before that on the old path, it does not say what is to be decided. The satchel has a single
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
const MOSS := &"moss"
const SHELTER := &"shelter"
const SWIM := &"swim"
const CROSSING := &"crossing"
const FERRY := &"ferry"
const BOULDER := &"boulder"
const DEAD_TREE := &"dead_tree"
const GRAVES := &"graves"
const SEVENTH := &"seventh"
const AT_THE_MILL := &"at_the_mill"
const AT_THE_POOL := &"at_the_pool"
const FEN := &"fen"
const FARMS := &"farms"
const FARM_FOLK := &"farm_folk"
const OLD_PATH := &"old_path"
const GATE := &"gate"
const LANDMARKS := &"landmarks"
const DITCH := &"ditch"
const GLIDE := &"glide"
const SAND_PIT := &"sand_pit"
const CLEFT := &"cleft"
const LISTEN := &"listen"
const FREE_PLAY := &"free_play"
## Instead of the clinic, for whoever is tired at the farms.
const HAY := &"hay"

## So many friends are company enough; then practice does more. A sixth would also
## bring out one more of the rival's.
const COMPANY := 5

const LINES: Dictionary[StringName, String] = {
	MEET_FAMILIAR: "Look into the cold locomotive on the tracks in Brassleaf.",
	FIRST_FRIEND: "Offer a treat to the green one by the signpost east of town.",
	TWO_FIT: "Rest at the town clinic. Two fit friends are safer than one.",
	POOL: "Clear the choked pool in east Fernwood. Two gold eyes wait.",
	LESSON: "Stand still with {name} in the ferns north of the pool.",
	MORE_FRIENDS: "Make one more friend in Fernwood, east of town.",
	PRACTICE: "Practice with the wild creatures in Fernwood, east of town.",
	REST: "Let your tired friends rest at the town clinic.",
	RIVAL: "Talk to Corin Vale where the path leaves town to the east.",
	HOLLOW: "Let {name} light the way into the Hollow in the east.",
	SLUICE: "The roots have let go. Walk on to the far end of the Hollow.",
	BURROW: "Keep still with {name} at the burrow east of the clinic.",
	TUNNEL: "Let {name} dig at the old stump in north Fernwood.",
	MOSS: "Keep still on the moss in south Fernwood, beside your prints.",
	SHELTER: "In the morning, stand still by the prints before the Hollow.",
	SWIM: "Stand still on the jetty at the ice pond, south of the town.",
	CROSSING: "Let {name} swim the raft's line over the ice pond.",
	FERRY: "In the evening, look out over the ice pond south of town.",
	BOULDER: "Lean on the boulder with the Mossbarrow, north of the path.",
	DEAD_TREE: "Push the leaning tree with {name}, south in the Hollow.",
	GRAVES: "Stand still with the one who counts, at the graves up north.",
	SEVENTH: "Look for a seventh stone at the graves in north Fernwood.",
	AT_THE_MILL: "After dusk, stand still before the mill wheel in Brassleaf.",
	AT_THE_POOL: "After dusk, stand still beside the pool in east Fernwood.",
	FEN: "After dusk, wait at the fen behind the graves, and follow.",
	FARMS: "Walk west out of Brassleaf, past the signpost, to the farms.",
	FARM_FOLK: "Ask at the farms about the old path: farmyard and orchard.",
	OLD_PATH: "Wait for dusk in the hay at the farms. Watch the old path.",
	GATE: "Go to the tied gate at the farms, south of the railway bank.",
	LANDMARKS: "Look closely at what stands out at the farms, west of town.",
	DITCH: "Push the stone out of the ditch at the farms, by the barley.",
	GLIDE: "By day, watch the birds on the railway bank at the farms.",
	SAND_PIT: "Let {name} take a line over the sand pit at the farms.",
	CLEFT: "In the evening, cross the cleft in the north of the Hollow.",
	LISTEN: "Stand still beside Antlermoth in the Hollow, and take turns.",
	FREE_PLAY: "Look around Brassleaf and Fernwood, and see what has changed.",
	HAY: "Let your tired friends rest in the hay by the farm barn.",
}
## These have to be done at the farms. While the player is there, the line at the top is
## quiet about every other.
const AT_THE_FARMS: Array[StringName] = [HAY, FARM_FOLK, OLD_PATH, GATE, LANDMARKS, DITCH, GLIDE, SAND_PIT]
## Where the next friend can be found, by species: how it looks in its picture, and what
## stands near its home.
const FRIEND_LINES: Dictionary[StringName, String] = {
	&"mossling": "Offer a treat to the green one by the signpost east of town.",
	&"srmimilghel": "Tire the wide one in the clearing, then offer it a treat.",
	&"cindervole": "Tire the orange one west of the pool, then offer it a treat.",
	&"gloamoth": "Tire the pale moth north of the pool, then offer it a treat.",
	&"lambcap": "Offer a treat to the woolly one on the farm pasture.",
}


## What to do next, for a player who stands at `place`.
## `is_resting` tells of a spawn whether its creature is tired after a battle. The screens ask
## GameSession.goal(), which has it from the world, so that all of them say the same.
static func line(
	party: Array[CreatureInstance], world_state: WorldState, place := Vector2.INF, is_resting := Callable()
) -> String:
	var present := step(party, world_state, place)
	var text := LINES[present]
	if _finds_farm_friend(present, world_state, place):
		text = FRIEND_LINES[FarmsLayout.FRIEND]
	elif present == MORE_FRIENDS:
		var friend := next_friend(world_state)
		if is_resting.is_valid():
			var species := ContentCatalog.creature(friend.creature)
			if is_resting.call(friend):
				return "Practice in Fernwood while %s rests." % species.species_name
			if species.recruitment != null:
				match species.recruitment.kind:
					RecruitmentCondition.Kind.CALM_THEN_TREAT:
						return "Tire %s %s, then offer it a treat." % [species.species_name, friend.whereabouts]
					RecruitmentCondition.Kind.TREAT:
						return "Offer a treat to %s %s." % [species.species_name, friend.whereabouts]
		text = FRIEND_LINES.get(friend.creature, text)
	return text.replace("{name}", WaterDecision.familiar_name(world_state))


## The same for the line at the top, which speaks without being asked. It is empty while the
## player looks around at the farms and the next step is elsewhere. Whoever wants to know it
## there opens the satchel.
static func line_at(
	place: Vector2, party: Array[CreatureInstance], world_state: WorldState, is_resting := Callable()
) -> String:
	var present := step(party, world_state, place)
	if ExplorationWorld.is_at_farms(place) and not present in AT_THE_FARMS and not _finds_farm_friend(present, world_state, place):
		return ""
	return line(party, world_state, place, is_resting)


static func _finds_farm_friend(present: StringName, world_state: WorldState, place: Vector2) -> bool:
	return (
		present in [FIRST_FRIEND, MORE_FRIENDS] and ExplorationWorld.is_at_farms(place)
		and not world_state.get_fact(ContentCatalog.spawn(FarmsLayout.FRIEND).fact())
	)


static func step(party: Array[CreatureInstance], world_state: WorldState, place := Vector2.INF) -> StringName:
	var present := _step(party, world_state)
	# The hay is as good as the clinic, for those whom a rest would help.
	if present in [REST, TWO_FIT] and ExplorationWorld.is_at_farms(place):
		if party.any(func(creature: CreatureInstance) -> bool: return creature.current_hp < creature.max_hp()):
			return HAY
	return present


static func _step(party: Array[CreatureInstance], world_state: WorldState) -> StringName:
	if str(world_state.get_fact(&"familiar_name", "")).is_empty():
		return MEET_FAMILIAR
	if WaterDecision.made(world_state) != WaterDecision.UNDECIDED:
		var left := _digging(world_state)
		if left.is_empty():
			left = _tracking(world_state)
		if left.is_empty():
			left = _swimming(world_state)
		if left.is_empty():
			left = _moving(world_state)
		if left.is_empty():
			left = _remembering(world_state)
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


## What is left of learning to follow a track, and of the way that only a nose finds, or
## empty. The story needs neither, so the guide speaks of them only after its end.
static func _tracking(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.TRACK_FACT):
		return MOSS
	return &"" if world_state.get_fact(&"shelter_open") else SHELTER


## What is left of learning to swim, and of what lies across the water, or empty.
static func _swimming(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.SWIM_FACT):
		return SWIM
	if not world_state.get_fact(&"pond_stone_read"):
		return CROSSING
	return &"" if world_state.get_fact(&"pond_ferry_seen") else FERRY


## What is left of learning to move heavy things, and of the first one worth moving, or empty.
## The ditch is at the farms, so it comes after them. Nobody is ever sent to the log.
static func _moving(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.MOVE_FACT):
		return BOULDER
	return &"" if world_state.get_fact(&"hollow_tree_fell", 0) > 0 else DEAD_TREE


## What is left of learning to see who was here before, and of where that leads, or empty.
## One of them is named, where the water is now; the others are for whoever looks around.
static func _remembering(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.REVEAL_FACT):
		return GRAVES
	if not world_state.get_fact(&"graves_stone_laid"):
		return SEVENTH
	if not world_state.get_fact(&"spirit_seen_wader"):
		return AT_THE_POOL if WaterDecision.made(world_state) == WaterDecision.POOL else AT_THE_MILL
	return &"" if world_state.get_fact(&"fen_crossed") else FEN


## The farms are no part of the story either, so they come last. Whoever has been there
## hears both sides, watches the old path and decides, then finds the places worth finding,
## and last lets the water run.
static func _farms(world_state: WorldState) -> StringName:
	if not world_state.get_fact(FarmsLayout.FOUND):
		return FARMS
	if PathDecision.made(world_state) == PathDecision.UNDECIDED:
		if not PathDecision.is_heard(world_state):
			return FARM_FOLK
		return GATE if PathDecision.is_understood(world_state) else OLD_PATH
	var is_found := func(fact: StringName) -> bool: return world_state.get_fact(fact)
	if not FarmsLayout.LANDMARKS.all(is_found):
		return LANDMARKS
	return _gliding(world_state) if world_state.get_fact(&"farms_ditch_open") else DITCH


## What is left of learning to glide, and of what nobody reaches without it. What the very
## old ones show is about both decisions, so listening comes last, and then free play.
static func _gliding(world_state: WorldState) -> StringName:
	if not world_state.get_fact(Familiar.GLIDE_FACT):
		return GLIDE
	if not world_state.get_fact(&"glided_sand"):
		return SAND_PIT
	if not world_state.get_fact(&"glided_cleft"):
		return CLEFT
	return FREE_PLAY if world_state.get_fact(Familiar.LISTEN_FACT) else LISTEN


## Friends may all be at the sanctuary, so the party alone does not tell.
static func _has_friend(party: Array[CreatureInstance], world_state: WorldState) -> bool:
	if party.size() > 1 or world_state.get_fact(&"brackenewt_joined"):
		return true
	return ContentCatalog.spawns().any(
		func(spawn: SpawnDefinition) -> bool: return world_state.get_fact(spawn.fact())
	)
