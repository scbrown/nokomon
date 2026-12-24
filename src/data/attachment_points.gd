class_name AttachmentPoints
extends RefCounted
## Attachment points for cosmetics, of the creatures and the familiar, generated
## from the Pixelsrc sources by scripts/build_pixel_assets.py.
##
## A creature animation has one track per point (head, neck): one position per
## frame in battle texture pixels, or null where the frame hides the point. An
## accessory names the point it attaches to and its own origin, the pixel of
## the accessory that sits on the point.
##
## The familiar is no creature. It has animations for each direction, and some
## accessories have a second picture for a wearer that turns its back.

const DATA_PATH := "res://assets/gen/creature_points.json"
## Stands in the place of a creature ID.
const FAMILIAR := &"familiar"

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
	var animations: Dictionary = (
		data().get("familiar", {}) if creature_id == FAMILIAR
		else data().get("creatures", {}).get(String(creature_id), {})
	)
	var track = animations.get(String(animation), {}).get(String(point_name))
	if not track is Array or frame < 0 or frame >= track.size() or track[frame] == null:
		return null
	return Vector2i(int(track[frame][0]), int(track[frame][1]))


## Top-left position of the accessory on that frame, in creature texture
## pixels, or null when the creature has no such point on that frame.
static func accessory_position(
	creature_id: StringName, animation: StringName, frame: int, accessory_id: StringName
) -> Variant:
	var point_name := accessory_point(accessory_id)
	if point_name.is_empty():
		return null
	var at = point(creature_id, animation, frame, point_name)
	if at == null:
		return null
	var origin: Array = _anchor(accessory_id, animation)["origin"]
	return at - Vector2i(int(origin[0]), int(origin[1]))


## Is this known accessory seen from behind, and does it look different there?
static func _shows_back(accessory_id: StringName, animation: StringName) -> bool:
	return String(animation).ends_with("_up") and data()["accessories"][String(accessory_id)].has("back")


## Origin and size of the picture of a known accessory in that animation.
static func _anchor(accessory_id: StringName, animation: StringName) -> Dictionary:
	var accessory: Dictionary = data()["accessories"][String(accessory_id)]
	return accessory["back"] if _shows_back(accessory_id, animation) else accessory


static func accessory_texture_path(accessory_id: StringName) -> String:
	return "res://assets/gen/%s.png" % accessory_id


## The creature point an accessory attaches to, or an empty name.
static func accessory_point(accessory_id: StringName) -> StringName:
	var accessory = data().get("accessories", {}).get(String(accessory_id))
	return StringName(accessory["point"]) if accessory is Dictionary else &""


## Where worn cosmetics are drawn when the creature texture fills `rect`:
## [[picture, Rect2], ...] in point order, skipping hidden points. The picture is
## the accessory ID, with _back behind it when the accessory shows its back.
static func cosmetic_rects(
	rect: Rect2,
	texture_size: Vector2,
	creature_id: StringName,
	animation: StringName,
	frame: int,
	cosmetics: Dictionary
) -> Array:
	var result := []
	if texture_size.x <= 0 or texture_size.y <= 0:
		return result
	var scale := rect.size / texture_size
	# Sort as strings: StringName ordering is not alphabetical.
	var points: Array[String] = []
	for point_name in cosmetics.keys():
		points.append(String(point_name))
	points.sort()
	for point_name in points:
		var accessory := StringName(cosmetics.get(StringName(point_name), cosmetics.get(point_name, &"")))
		var at = accessory_position(creature_id, animation, frame, accessory)
		if at == null:
			continue
		var size: Array = _anchor(accessory, animation)["size"]
		var accessory_size := Vector2(float(size[0]), float(size[1]))
		var picture := StringName(accessory + "_back") if _shows_back(accessory, animation) else accessory
		result.append([picture, Rect2(rect.position + Vector2(at) * scale, accessory_size * scale)])
	return result


## Draw worn cosmetics on `canvas` over a creature texture drawn into `rect`.
static func draw_cosmetics(
	canvas: CanvasItem,
	rect: Rect2,
	texture_size: Vector2,
	creature_id: StringName,
	animation: StringName,
	frame: int,
	cosmetics: Dictionary
) -> void:
	for placed in cosmetic_rects(rect, texture_size, creature_id, animation, frame, cosmetics):
		var texture := accessory_texture(placed[0])
		if texture != null:
			canvas.draw_texture_rect(texture, placed[1], false)


static var _accessory_textures := {}


## The accessory's texture, kept alive: a canvas only holds the texture's RID,
## so a texture freed after _draw renders as a blank white rectangle.
static func accessory_texture(accessory_id: StringName) -> Texture2D:
	if not _accessory_textures.has(accessory_id):
		_accessory_textures[accessory_id] = load(accessory_texture_path(accessory_id))
	return _accessory_textures[accessory_id]
