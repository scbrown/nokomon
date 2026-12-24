class_name StoryGuide
extends RefCounted
## What the player could try next, as rules without nodes. The party and the
## facts of the world decide the step; nothing about it is saved.
##
## A line hints at a place or a creature. It gives no orders, and before the
## water decision it does not say what is to be decided.

const MEET_FAMILIAR := &"meet_familiar"
const FIRST_FRIEND := &"first_friend"
const TWO_FIT := &"two_fit"
const POOL := &"pool"
const LESSON := &"lesson"
const RIVAL := &"rival"
const HOLLOW := &"hollow"
const SLUICE := &"sluice"
const FREE_PLAY := &"free_play"

const LINES: Dictionary[StringName, String] = {
	MEET_FAMILIAR: "Something stirs in the cold locomotive at the end of the line.",
	FIRST_FRIEND: "East of Brassleaf the forest begins. Something small and green there is curious about you.",
	TWO_FIT: "Two fit companions are safer than one. The doctor in Brassleaf looks after tired ones for free.",
	POOL: "In the east of Fernwood, two gold eyes watch from a choked pool. They are not looking for a fight.",
	LESSON: "{name} keeps looking toward the pale moth's grove. The ferns below it would hide you both.",
	RIVAL: "Corin Vale, the surveyor's apprentice, waits where the path leaves Brassleaf.",
	HOLLOW: "With {name}'s light, the Hollow east of Fernwood is no longer too dark. Something keeps watch inside.",
	SLUICE: "The Hollow has grown calm, and the roots at its far end have drawn back.",
	FREE_PLAY: "The water has found its way. Brassleaf and Fernwood go on, and there is still much to see.",
}


static func line(party: Array[CreatureInstance], world_state: WorldState) -> String:
	return LINES[step(party, world_state)].replace("{name}", WaterDecision.familiar_name(world_state))


static func step(party: Array[CreatureInstance], world_state: WorldState) -> StringName:
	if str(world_state.get_fact(&"familiar_name", "")).is_empty():
		return MEET_FAMILIAR
	if WaterDecision.made(world_state) != WaterDecision.UNDECIDED:
		return FREE_PLAY
	# Nobody has to battle on the way to the sluice.
	if world_state.get_fact(&"guardian_calmed"):
		return SLUICE
	if not _has_friend(party, world_state):
		return FIRST_FRIEND
	if party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size() < 2:
		return TWO_FIT
	var rival_beaten: bool = world_state.get_fact(&"rival_beaten")
	# The pool can be left out, so whoever has gone on is not sent back to it.
	if not world_state.get_fact(&"brackenewt_joined") and not rival_beaten:
		return POOL
	if not world_state.get_fact(&"adaptation_glow"):
		return LESSON
	return HOLLOW if rival_beaten else RIVAL


## Friends may all be at the sanctuary, so the party alone does not tell.
static func _has_friend(party: Array[CreatureInstance], world_state: WorldState) -> bool:
	if party.size() > 1 or world_state.get_fact(&"brackenewt_joined"):
		return true
	return ContentCatalog.spawns().any(
		func(spawn: SpawnDefinition) -> bool: return world_state.get_fact(spawn.fact())
	)
