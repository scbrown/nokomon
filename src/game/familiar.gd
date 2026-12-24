class_name Familiar
extends Wearer
## The familiar's name, outfit and adaptations. It is no battle creature and has
## no place in the party. All of it is kept as facts of the world state, so a
## save from before the familiar could wear anything loads as it is.

const NAME_FACT := &"familiar_name"
const GLOW_FACT := &"adaptation_glow"
const BURROW_FACT := &"adaptation_burrow"
const TRACK_FACT := &"adaptation_track"
## What it has learned shows at once, and one thing never hides the other: light on
## its ears, paws brown with earth, and a snout green with moss. All looks have the same
## animations.
const FRAMES: Dictionary[String, SpriteFrames] = {
	"": preload("res://assets/gen/familiar/familiar_frames.tres"),
	"_glow": preload("res://assets/gen/familiar/familiar_glow_frames.tres"),
	"_burrow": preload("res://assets/gen/familiar/familiar_burrow_frames.tres"),
	"_glow_burrow": preload("res://assets/gen/familiar/familiar_glow_burrow_frames.tres"),
	"_track": preload("res://assets/gen/familiar/familiar_track_frames.tres"),
	"_glow_track": preload("res://assets/gen/familiar/familiar_glow_track_frames.tres"),
	"_burrow_track": preload("res://assets/gen/familiar/familiar_burrow_track_frames.tres"),
	"_glow_burrow_track": preload("res://assets/gen/familiar/familiar_glow_burrow_track_frames.tres"),
}
const PORTRAITS: Dictionary[String, Texture2D] = {
	"": preload("res://assets/gen/familiar_portrait.png"),
	"_glow": preload("res://assets/gen/familiar_portrait_glow.png"),
	"_burrow": preload("res://assets/gen/familiar_portrait_burrow.png"),
	"_glow_burrow": preload("res://assets/gen/familiar_portrait_glow_burrow.png"),
	"_track": preload("res://assets/gen/familiar_portrait_track.png"),
	"_glow_track": preload("res://assets/gen/familiar_portrait_glow_track.png"),
	"_burrow_track": preload("res://assets/gen/familiar_portrait_burrow_track.png"),
	"_glow_burrow_track": preload("res://assets/gen/familiar_portrait_glow_burrow_track.png"),
}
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


func digs() -> bool:
	return _facts.get_fact(BURROW_FACT) == true


func follows_tracks() -> bool:
	return _facts.get_fact(TRACK_FACT) == true


func frames() -> SpriteFrames:
	return FRAMES[_look()]


func portrait() -> Texture2D:
	return PORTRAITS[_look()]


func _look() -> String:
	return ("_glow" if glows() else "") + ("_burrow" if digs() else "") + ("_track" if follows_tracks() else "")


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
