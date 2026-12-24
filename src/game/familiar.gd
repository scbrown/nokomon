class_name Familiar
extends Wearer
## The familiar's name, outfit and adaptations. It is no battle creature and has
## no place in the party. All of it is kept as facts of the world state, so a
## save from before the familiar could wear anything loads as it is.

const NAME_FACT := &"familiar_name"
const GLOW_FACT := &"adaptation_glow"
const BURROW_FACT := &"adaptation_burrow"
const TRACK_FACT := &"adaptation_track"
const SWIM_FACT := &"adaptation_swim"
const REVEAL_FACT := &"adaptation_reveal"
## What it can learn, in the order in which the pictures name it. What it has learned shows
## at once, and one thing never hides the other: light on its ears, paws brown with earth, a
## snout green with moss, and a tail blue as deep water.
const MARKS: Dictionary[String, StringName] = {
	"_glow": GLOW_FACT, "_burrow": BURROW_FACT, "_track": TRACK_FACT, "_swim": SWIM_FACT,
}
const FRAMES_PATH := "res://assets/gen/familiar/familiar%s_frames.tres"
const PORTRAIT_PATH := "res://assets/gen/familiar_portrait%s.png"
## Attachment point -> the fact with the ID of what is worn there, or "".
const OUTFIT_FACTS: Dictionary[StringName, StringName] = {
	&"head": &"familiar_head", &"neck": &"familiar_neck",
}

## The pictures of every look, by the names of its marks, like "_glow_track".
## All looks have the same animations.
static var FRAMES := _frames_of_all()
static var PORTRAITS := _portraits_of_all()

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


func digs() -> bool:
	return _facts.get_fact(BURROW_FACT) == true


func follows_tracks() -> bool:
	return _facts.get_fact(TRACK_FACT) == true


func swims() -> bool:
	return _facts.get_fact(SWIM_FACT) == true


## Beside whom it sits down, the player can see them.
func shows_spirits() -> bool:
	return _facts.get_fact(REVEAL_FACT) == true


func frames() -> SpriteFrames:
	return FRAMES[_look()]


func portrait() -> Texture2D:
	return PORTRAITS[_look()]


func _look() -> String:
	var look := ""
	for mark in MARKS:
		if _facts.get_fact(MARKS[mark]) == true:
			look += mark
	return look


## Every combination of the marks, the plain look first.
static func looks() -> Array[String]:
	var result: Array[String] = [""]
	for mark in MARKS:
		for look: String in result.duplicate():
			result.append(look + mark)
	return result


static func _frames_of_all() -> Dictionary[String, SpriteFrames]:
	var result: Dictionary[String, SpriteFrames] = {}
	for look in looks():
		result[look] = load(FRAMES_PATH % look)
	return result


static func _portraits_of_all() -> Dictionary[String, Texture2D]:
	var result: Dictionary[String, Texture2D] = {}
	for look in looks():
		result[look] = load(PORTRAIT_PATH % look)
	return result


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
