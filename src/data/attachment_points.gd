class_name AttachmentPoints
extends RefCounted
## Creature attachment points for cosmetics, generated from the Pixelsrc
## sources by scripts/build_pixel_assets.py.
##
## A creature animation has one track per point (head, neck): one position per
## frame in battle texture pixels, or null where the frame hides the point. An
## accessory names the point it attaches to and its own origin, the pixel of
## the accessory that sits on the point. A creature that is too round for the
## common form of an accessory has a cut of its own, with its own origin and size.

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
	var at = point(creature_id, animation, frame, accessory_point(accessory_id))
	if at == null:
		return null
	var origin: Array = _form(accessory_id, creature_id)["origin"]
	return at - Vector2i(int(origin[0]), int(origin[1]))


## The picture of an accessory on that creature, or by itself.
static func accessory_texture_path(accessory_id: StringName, creature_id := &"") -> String:
	var cut := "_%s" % creature_id if _cuts(accessory_id).has(String(creature_id)) else ""
	return "res://assets/gen/%s%s.png" % [accessory_id, cut]


## Origin and size of an accessory as that creature wears it.
static func _form(accessory_id: StringName, creature_id: StringName) -> Dictionary:
	return _cuts(accessory_id).get(String(creature_id), data()["accessories"][String(accessory_id)])


static func _cuts(accessory_id: StringName) -> Dictionary:
	return data().get("accessories", {}).get(String(accessory_id), {}).get("cuts", {})


## The creature point an accessory attaches to, or an empty name.
static func accessory_point(accessory_id: StringName) -> StringName:
	var accessory = data().get("accessories", {}).get(String(accessory_id))
	return StringName(accessory["point"]) if accessory is Dictionary else &""


## Where worn cosmetics are drawn when the creature texture fills `rect`:
## [[accessory_id, Rect2], ...] in point order, skipping hidden points.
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
		var size: Array = _form(accessory, creature_id)["size"]
		var accessory_size := Vector2(float(size[0]), float(size[1]))
		result.append([accessory, Rect2(rect.position + Vector2(at) * scale, accessory_size * scale)])
	return result


## Draw worn cosmetics on `canvas` over a creature texture drawn into `rect`. What
## begins above `waist`, a row of the texture, is moved by `lean`.
static func draw_cosmetics(
	canvas: CanvasItem,
	rect: Rect2,
	texture_size: Vector2,
	creature_id: StringName,
	animation: StringName,
	frame: int,
	cosmetics: Dictionary,
	lean := Vector2.ZERO,
	waist := 0.0
) -> void:
	var waist_line := rect.position.y + waist * rect.size.y / maxf(texture_size.y, 1.0)
	for placed in cosmetic_rects(rect, texture_size, creature_id, animation, frame, cosmetics):
		var texture := accessory_texture(placed[0], creature_id)
		var place: Rect2 = placed[1]
		if place.position.y < waist_line:
			place.position += lean
		if texture != null:
			canvas.draw_texture_rect(texture, place, false)


static var _accessory_textures := {}


## The accessory's texture, kept alive: a canvas only holds the texture's RID,
## so a texture freed after _draw renders as a blank white rectangle.
static func accessory_texture(accessory_id: StringName, creature_id := &"") -> Texture2D:
	var path := accessory_texture_path(accessory_id, creature_id)
	if not _accessory_textures.has(path):
		_accessory_textures[path] = load(path)
	return _accessory_textures[path]
