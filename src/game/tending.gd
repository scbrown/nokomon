class_name Tending
extends RefCounted
## Healing between battles: a friend who is fit and has a healing move equipped can
## tend one hurt member of the party, itself included, once until it has rested.


## The move it would tend with, or null.
static func move_of(creature: CreatureInstance) -> MoveDefinition:
	for id in creature.equipped_moves:
		if ContentCatalog.move(id).has_effect(MoveEffect.Kind.HEAL):
			return ContentCatalog.move(id)
	return null


static func can_tend(creature: CreatureInstance) -> bool:
	return move_of(creature) != null and not creature.is_fainted() and not creature.has_tended


## The part of maximum HP that the move restores, all its turns together.
static func share_of(move: MoveDefinition) -> float:
	var share := 0.0
	for effect in move.effects:
		if effect.kind == MoveEffect.Kind.HEAL:
			share += effect.amount * maxi(effect.turns, 1)
	return share


## Whether the move would do anything for this one. A fainted creature needs rest.
static func would_help(move: MoveDefinition, patient: CreatureInstance) -> bool:
	if patient.is_fainted():
		return false
	return patient.current_hp < patient.max_hp() or (
		not patient.status.is_empty() and move.has_effect(MoveEffect.Kind.CLEANSE)
	)


## Returns the HP restored, or -1 when nothing was done. Like in a battle, a move that
## cleanses also ends the status.
static func tend(healer: CreatureInstance, patient: CreatureInstance) -> int:
	if not can_tend(healer) or not would_help(move_of(healer), patient):
		return -1
	var move := move_of(healer)
	var before := patient.current_hp
	patient.current_hp = mini(before + maxi(1, roundi(patient.max_hp() * share_of(move))), patient.max_hp())
	if move.has_effect(MoveEffect.Kind.CLEANSE):
		patient.status = &""
	healer.has_tended = true
	return patient.current_hp - before
