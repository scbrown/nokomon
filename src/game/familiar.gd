class_name Familiar
extends Wearer
## The familiar's name, outfit and adaptations. It is no battle creature and has
## no place in the party. All of it is kept as facts of the world state, so a
## save from before the familiar could wear anything loads as it is.

const NAME_FACT := &"familiar_name"
const GLOW_FACT := &"adaptation_glow"
## Attachment point -> the fact with the ID of what is worn there, or "".
const OUTFIT_FACTS: Dictionary[StringName, StringName] = {
	&"head": &"familiar_head", &"neck": &"familiar_neck",
}

var _facts: WorldState


func _init(world_state: WorldState) -> void:
	_facts = world_state
	for point_name in OUTFIT_FACTS:
		var id := StringName(str(_facts.get_fact(OUTFIT_FACTS[point_name], "")))
		# An item that this version does not know is not worn.
		if ContentCatalog.item(id) != null and AttachmentPoints.accessory_point(id) == point_name:
			cosmetics[point_name] = id


## Empty until the opening scene has named it.
func called() -> String:
	return str(_facts.get_fact(NAME_FACT, ""))


func rename(given: String) -> void:
	_facts.set_fact(NAME_FACT, given)


func glows() -> bool:
	return _facts.get_fact(GLOW_FACT) == true


func has_place(point_name: StringName) -> bool:
	return AttachmentPoints.point(AttachmentPoints.FAMILIAR, &"idle_down", 0, point_name) != null


func wear(accessory_id: StringName) -> bool:
	if not super(accessory_id):
		return false
	_facts.set_fact(OUTFIT_FACTS[AttachmentPoints.accessory_point(accessory_id)], String(accessory_id))
	return true


func take_off(point_name: StringName) -> bool:
	if not super(point_name):
		return false
	_facts.set_fact(OUTFIT_FACTS[point_name], "")
	return true
