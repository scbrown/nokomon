class_name CreatureInstance
extends RefCounted

var definition: CreatureDefinition
var nickname: String
var level: int
var current_hp: int
## Worn cosmetics: attachment point -> accessory item id. Stat-neutral.
var cosmetics: Dictionary = {}


func _init(creature_definition: CreatureDefinition, creature_level: int, given_name := "") -> void:
	definition = creature_definition
	level = creature_level
	nickname = given_name if not given_name.is_empty() else definition.species_name
	current_hp = max_hp()


func max_hp() -> int:
	return definition.base_max_hp + level * 2


func is_fainted() -> bool:
	return current_hp <= 0


func receive_damage(amount: int) -> int:
	var previous := current_hp
	current_hp = maxi(0, current_hp - maxi(amount, 0))
	return previous - current_hp


## Can this creature wear the accessory? It needs the accessory's point.
func can_wear(accessory_id: StringName) -> bool:
	var point_name := AttachmentPoints.accessory_point(accessory_id)
	return (
		not point_name.is_empty()
		and AttachmentPoints.point(definition.id, &"idle", 0, point_name) != null
	)


## Wear the accessory, replacing any on the same point.
func wear(accessory_id: StringName) -> bool:
	if not can_wear(accessory_id):
		return false
	cosmetics[AttachmentPoints.accessory_point(accessory_id)] = accessory_id
	return true
