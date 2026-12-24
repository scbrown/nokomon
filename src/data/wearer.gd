@abstract
class_name Wearer
extends RefCounted
## Whoever has a given name and can wear cosmetics: a creature or the familiar.

## Worn cosmetics: attachment point -> accessory item id. Stat-neutral.
var cosmetics: Dictionary = {}


## The given name.
@abstract func called() -> String


## Is there a place for something on this attachment point?
@abstract func has_place(point_name: StringName) -> bool


func can_wear(accessory_id: StringName) -> bool:
	var point_name := AttachmentPoints.accessory_point(accessory_id)
	return not point_name.is_empty() and has_place(point_name)


## Wear the accessory, replacing any on the same point.
func wear(accessory_id: StringName) -> bool:
	if not can_wear(accessory_id):
		return false
	cosmetics[AttachmentPoints.accessory_point(accessory_id)] = accessory_id
	return true


## Take off what is worn on this attachment point.
func take_off(point_name: StringName) -> bool:
	return cosmetics.erase(point_name)
