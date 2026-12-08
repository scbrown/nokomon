class_name AttachmentPoints
extends RefCounted
## Creature attachment points for cosmetics, generated from the Pixelsrc
## sources by scripts/build_pixel_assets.py.
##
## A creature animation has one track per point (head, neck): one position per
## frame in battle texture pixels, or null where the frame hides the point. An
## accessory names the point it attaches to and its own origin, the pixel of
## the accessory that sits on the point.

const DATA_PATH := "res://assets/gen/creature_points.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func creature_ids() -> Array:
	return data().get("creatures", {}).keys()


static func accessory_ids() -> Array:
	return data().get("accessories", {}).keys()


## Position of `point_name` on `frame` of the creature's `animation`, or null.
static func point(
	creature_id: StringName, animation: StringName, frame: int, point_name: StringName
) -> Variant:
	var tracks: Dictionary = data().get("creatures", {}).get(String(creature_id), {}).get(
		String(animation), {}
	)
	var track = tracks.get(String(point_name))
	if not track is Array or frame < 0 or frame >= track.size() or track[frame] == null:
		return null
	return Vector2i(int(track[frame][0]), int(track[frame][1]))


## Top-left position of the accessory on that frame, in creature texture
## pixels, or null when the creature has no such point on that frame.
static func accessory_position(
	creature_id: StringName, animation: StringName, frame: int, accessory_id: StringName
) -> Variant:
	var accessory = data().get("accessories", {}).get(String(accessory_id))
	if not accessory is Dictionary:
		return null
	var at = point(creature_id, animation, frame, StringName(accessory["point"]))
	if at == null:
		return null
	return at - Vector2i(int(accessory["origin"][0]), int(accessory["origin"][1]))


static func accessory_texture_path(accessory_id: StringName) -> String:
	return "res://assets/gen/%s.png" % accessory_id
