class_name EncounterDefinition
extends Resource
## The fixed party of someone who waits in the world, in the order it is sent out.

@export var id: StringName
@export var kind := BattleState.Kind.RIVAL
@export var creatures: Array[EncounterCreature] = []


## New, healthy creatures for one battle.
func create_party() -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for creature in creatures:
		var definition := ContentCatalog.creature(creature.species)
		party.append(CreatureInstance.new(definition, creature.level, creature.given_name))
	return party
