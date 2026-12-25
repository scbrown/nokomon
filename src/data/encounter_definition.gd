class_name EncounterDefinition
extends Resource
## The fixed party of someone who waits in the world, in the order it is sent out.

@export var id: StringName
@export var kind := BattleState.Kind.RIVAL
@export var creatures: Array[EncounterCreature] = []
## They come last, and only against a full party that is fit to battle.
@export var against_full_party: Array[EncounterCreature] = []
## Readiness.margin() from which even a player who strikes with anything mostly wins.
@export_range(-100, 100) var ready_margin := 0


## New, healthy creatures for one battle against so many who can battle.
func create_party(against := 0) -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for creature in creatures + (against_full_party if against >= SaveData.MAX_PARTY_SIZE else []):
		var definition := ContentCatalog.creature(creature.species)
		var instance := CreatureInstance.new(definition, creature.level, creature.given_name)
		if not creature.moves.is_empty():
			instance.equip(creature.moves)
		party.append(instance)
	return party
