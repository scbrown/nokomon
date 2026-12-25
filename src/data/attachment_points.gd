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
## accessories have a second picture for a wearer that turns its back. A creature
## that is too round for the common form of an accessory has a cut of its own.
##
## The two creatures drawn by hand have finer pixels than the cosmetics. Whoever draws
## one says how large a pixel of the cosmetics is there: as large as in the creatures
## around it. Their neckwear is shown only within a part of their picture, because how
## much of it fits depends on that.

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
	var origin: Array = _anchor(accessory_id, creature_id, animation)["origin"]
	return at - Vector2i(int(origin[0]), int(origin[1]))


## The picture of a known accessory on that wearer in that animation: the accessory
## ID, with _back or the ID of the creature behind it when it has a form for that.
static func accessory_picture(accessory_id: StringName, creature_id: StringName, animation: StringName) -> StringName:
	var accessory: Dictionary = data()["accessories"][String(accessory_id)]
	if accessory.get("cuts", {}).has(String(creature_id)):
		return StringName("%s_%s" % [accessory_id, creature_id])
	if String(animation).ends_with("_up") and accessory.has("back"):
		return StringName(accessory_id + "_back")
	return accessory_id


## Origin and size of that picture.
static func _anchor(accessory_id: StringName, creature_id: StringName, animation: StringName) -> Dictionary:
	var accessory: Dictionary = data()["accessories"][String(accessory_id)]
	var form := String(accessory_picture(accessory_id, creature_id, animation)).trim_prefix(accessory_id + "_")
	if form == "back":
		return accessory["back"]
	return accessory.get("cuts", {}).get(form, accessory)


static func accessory_texture_path(accessory_id: StringName) -> String:
	return "res://assets/gen/%s.png" % accessory_id


## The creature point an accessory attaches to, or an empty name.
static func accessory_point(accessory_id: StringName) -> StringName:
	var accessory = data().get("accessories", {}).get(String(accessory_id))
	return StringName(accessory["point"]) if accessory is Dictionary else &""


## Where worn cosmetics are drawn when the creature texture fills `rect`:
## [[picture, Rect2, the part of the picture that is shown there], ...] in point order,
## skipping hidden points. `pixel` is the size of a cosmetic's pixel on the canvas; 0
## makes it that of the creature's own.
static func cosmetic_rects(
	rect: Rect2,
	texture_size: Vector2,
	creature_id: StringName,
	animation: StringName,
	frame: int,
	cosmetics: Dictionary,
	pixel := 0.0
) -> Array:
	var result := []
	if texture_size.x <= 0 or texture_size.y <= 0:
		return result
	var scale := rect.size / texture_size
	var grain := scale if pixel <= 0.0 else Vector2(pixel, pixel)
	# Sort as strings: StringName ordering is not alphabetical.
	var points: Array[String] = []
	for point_name in cosmetics.keys():
		points.append(String(point_name))
	points.sort()
	for point_name in points:
		var accessory := StringName(cosmetics.get(StringName(point_name), cosmetics.get(point_name, &"")))
		var at = point(creature_id, animation, frame, accessory_point(accessory))
		if at == null:
			continue
		var anchor := _anchor(accessory, creature_id, animation)
		var corner := rect.position + Vector2(at) * scale - Vector2(anchor["origin"][0], anchor["origin"][1]) * grain
		var part := Rect2(0, 0, anchor["size"][0], anchor["size"][1])
		var area = data().get("neck_areas", {}).get(String(creature_id))
		if area != null and point_name == "neck":
			# In whole pixels of the cosmetic.
			var from := rect.position + Vector2(area[0], area[1]) * scale
			var to := from + Vector2(area[2], area[3]) * scale
			part = part.intersection(Rect2(((from - corner) / grain).round(), Vector2.ZERO).expand(((to - corner) / grain).round()))
		var picture := accessory_picture(accessory, creature_id, animation)
		result.append([picture, Rect2(corner + part.position * grain, part.size * grain), part])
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
	waist := 0.0,
	pixel := 0.0
) -> void:
	var waist_line := rect.position.y + waist * rect.size.y / maxf(texture_size.y, 1.0)
	for placed in cosmetic_rects(rect, texture_size, creature_id, animation, frame, cosmetics, pixel):
		var texture := accessory_texture(placed[0])
		var place: Rect2 = placed[1]
		if place.position.y < waist_line:
			place.position += lean
		if texture != null:
			canvas.draw_texture_rect_region(texture, place, placed[2])


static var _accessory_textures := {}


## The accessory's texture, kept alive: a canvas only holds the texture's RID,
## so a texture freed after _draw renders as a blank white rectangle.
static func accessory_texture(accessory_id: StringName) -> Texture2D:
	if not _accessory_textures.has(accessory_id):
		_accessory_textures[accessory_id] = load(accessory_texture_path(accessory_id))
	return _accessory_textures[accessory_id]


## There may be pictures now that were not there before.
static func forget_pictures() -> void:
	_accessory_textures.clear()
