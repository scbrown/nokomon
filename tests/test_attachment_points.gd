extends SceneTree

const POINTS := [&"head", &"neck"]
## Creatures already in the game. Art made ahead of its creature data is listed
## in the attachment points too, and is checked here once that data exists.
const PLAYABLE := [
	"brackenewt", "cindervole", "gloamoth", "mossling", "sparchin", "levinback", "lambcap", "ringram", "galewit",
]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ids := AttachmentPoints.creature_ids()
	for id: String in PLAYABLE:
		_expect(id in ids, "%s has attachment points" % id)
	_expect(AttachmentPoints.accessory_ids().size() == 6, "three head and three neck cosmetics")
	for id: String in ids:
		var path := "res://src/data/creatures/%s.tres" % id
		if not id in PLAYABLE and not ResourceLoader.exists(path):
			continue
		var definition: CreatureDefinition = load(path)
		_expect(definition != null and definition.id == StringName(id), "%s resource" % id)
		if definition == null:
			continue
		var idle := definition.battle_idle
		for frame in idle.get_frame_count(&"idle"):
			var image := _image(idle.get_frame_texture(&"idle", frame).resource_path)
			var size := image.get_size()
			for point_name: StringName in POINTS:
				var at = AttachmentPoints.point(StringName(id), &"idle", frame, point_name)
				_expect(at != null, "%s frame %d has %s" % [id, frame, point_name])
				if at == null:
					continue
				_expect(Rect2i(Vector2i.ZERO, size).has_point(at), "%s %s inside canvas" % [id, point_name])
				_expect(image.get_pixelv(at).a > 0.0, "%s %s sits on the creature" % [id, point_name])
			for accessory: String in AttachmentPoints.accessory_ids():
				var position = AttachmentPoints.accessory_position(
					StringName(id), &"idle", frame, StringName(accessory)
				)
				_expect(position != null, "%s places %s" % [id, accessory])
				if position != null:
					var art := _image(AttachmentPoints.accessory_texture_path(
						AttachmentPoints.accessory_picture(accessory, id, &"idle")
					))
					_expect(_overlaps(image, art, position), "%s on %s frame %d" % [accessory, id, frame])
	_test_familiar()
	_expect(AttachmentPoints.point(&"brackenewt", &"idle", 9, &"head") == null, "no frame 9")
	_expect(AttachmentPoints.point(&"brackenewt", &"idle", 0, &"tail") == null, "no tail point")
	_expect(
		AttachmentPoints.accessory_position(&"brackenewt", &"idle", 0, &"copper_goggles")
		== Vector2i(7, 5),
		"goggles origin [4, 2] on head [11, 7]"
	)
	print("attachment points: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Every frame of the familiar, in both looks and all four directions.
func _test_familiar() -> void:
	var checked := 0
	for look: String in ["familiar", "familiar_glow"]:
		var frames: SpriteFrames = load("res://assets/gen/familiar/%s_frames.tres" % look)
		for animation in frames.get_animation_names():
			for frame in frames.get_frame_count(animation):
				var label := "%s %s %d" % [look, animation, frame]
				var image := frames.get_frame_texture(animation, frame).get_image()
				image.convert(Image.FORMAT_RGBA8)
				for point_name: StringName in POINTS:
					var at = AttachmentPoints.point(AttachmentPoints.FAMILIAR, animation, frame, point_name)
					_expect(at != null and image.get_pixelv(at).a > 0.0, "%s has %s" % [label, point_name])
				for accessory: StringName in AttachmentPoints.accessory_ids():
					var worn := {AttachmentPoints.accessory_point(accessory): accessory}
					var placed := AttachmentPoints.cosmetic_rects(
						Rect2(0, 0, 24, 24), Vector2(24, 24), AttachmentPoints.FAMILIAR, animation, frame, worn
					)
					_expect(placed.size() == 1, "%s wears %s" % [label, accessory])
					if placed.is_empty():
						continue
					var art := _image(AttachmentPoints.accessory_texture_path(placed[0][0]))
					var place: Rect2 = placed[0][1]
					_expect(Vector2(art.get_size()) == place.size, "%s: the size of %s" % [label, placed[0][0]])
					_expect(_overlaps(image, art, Vector2i(place.position)), "%s: %s sits on it" % [label, accessory])
					# No lenses and no bell on its back.
					var has_back: bool = accessory not in [&"straw_boater", &"bowler_hat"]
					var is_back: bool = String(placed[0][0]).ends_with("_back")
					_expect(is_back == (has_back and animation.ends_with("_up")), "%s: the right side of %s" % [label, accessory])
					checked += 1
	_expect(checked == 2 * 24 * 6, "two looks, 24 frames, six cosmetics: %d" % checked)


func _image(path: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image


## Does any opaque accessory pixel land on an opaque creature pixel?
func _overlaps(creature: Image, accessory: Image, at: Vector2i) -> bool:
	for y in accessory.get_height():
		for x in accessory.get_width():
			var p := at + Vector2i(x, y)
			if accessory.get_pixel(x, y).a > 0.0 and Rect2i(Vector2i.ZERO, creature.get_size()).has_point(p):
				if creature.get_pixelv(p).a > 0.0:
					return true
	return false


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
