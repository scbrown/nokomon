extends SceneTree

const Checks := preload("res://workbench/creature_checks.gd")
const POINTS := [&"head", &"neck"]
## The owner of the game drew these by hand. What they wear is drawn over them; not one
## pixel of the pictures themselves may change.
const HAND_DRAWN: Dictionary[StringName, String] = {
	&"ampust": "3f3ebd6b64140470e182ce995b285aaf921b299a93d903c71971890578909b02",
	&"srmimilghel": "deba47f28f02327a0e708a3b950bbae766bd0ac66df0cdeefb586496d773ec56",
}
## How many pixels of the picture one of a cosmetic covers, in every place and window:
## 2 to 3.5 on Srmimilghel, 4 to 6 on Ampust.
const GRAINS: Dictionary[StringName, Array] = {
	&"ampust": [4.0, 5.0, 5.8, 6.0], &"srmimilghel": [2.0, 2.3, 2.67, 3.0, 3.5],
}

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(AttachmentPoints.accessory_ids().size() == 10, "five head and five neck cosmetics")
	for creature in ContentCatalog.creatures():
		for problem in Checks.places(creature):
			_expect(false, "%s: %s" % [creature.id, problem])
	for id in HAND_DRAWN:
		_test_hand_drawn(ContentCatalog.creature(id))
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


## The picture is the owner's, and every cosmetic sits on it at every size.
func _test_hand_drawn(definition: CreatureDefinition) -> void:
	var id := definition.id
	var path := definition.battle_texture.resource_path
	_expect(FileAccess.get_sha256(path) == HAND_DRAWN[id], "%s is as its owner drew it" % id)
	_expect(definition.battle_idle == null, "%s has one frame" % id)
	var image := _image(path)
	var size := Vector2(image.get_size())
	for point_name: StringName in POINTS:
		var at = AttachmentPoints.point(id, &"idle", 0, point_name)
		_expect(at != null and image.get_pixelv(at).a > 0.0, "%s has %s" % [id, point_name])
	for accessory: StringName in AttachmentPoints.accessory_ids():
		var point_name := AttachmentPoints.accessory_point(accessory)
		for grain: float in GRAINS[id]:
			var label := "%s on %s, %s to a pixel" % [accessory, id, grain]
			var placed := AttachmentPoints.cosmetic_rects(Rect2(Vector2.ZERO, size), size, id, &"idle", 0, {point_name: accessory}, grain)
			_expect(placed.size() == 1, label)
			var place: Rect2 = placed[0][1]
			var part: Rect2 = placed[0][2]
			_expect(part == Rect2(Rect2i(part)) and place.size.is_equal_approx(part.size * grain), label + ": whole pixels")
			# A hat or a wreath stands on the head with its lower edge, all else lies on the creature.
			var touching := Vector2(place.get_center().x, place.end.y - 1.0) if accessory in [&"bowler_hat", &"straw_boater", &"marigold_wreath"] else place.get_center()
			_expect(image.get_pixelv(Vector2i(touching)).a > 0.0, label + ": it touches")
			if point_name != &"neck":
				continue
			var body: Rect2 = Rect2(image.get_used_rect())
			_expect(place.end.y <= body.end.y + grain, label + ": off the ground")
			if id == &"srmimilghel":
				# From one side of the box to the other, and no farther.
				_expect(absf(place.position.x - 16.0) <= grain and absf(place.end.x - 112.0) <= grain, label + ": %s" % place)
			else:
				# Up to the cape.
				_expect(absf(place.position.y - 148.0) <= grain, label + ": %s" % place)


## Every frame of the familiar in all four directions, plain and with every mark. No mark
## changes its shape, see test_familiar_sprites.gd.
func _test_familiar() -> void:
	var checked := 0
	for look: String in [Familiar.looks().front(), Familiar.looks().back()]:
		var frames := Familiar.frames_of(look)
		for animation in frames.get_animation_names():
			for frame in frames.get_frame_count(animation):
				var label := "familiar%s %s %d" % [look, animation, frame]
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
	_expect(checked == 2 * 57 * 10, "two looks, 57 frames, ten cosmetics: %d" % checked)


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
