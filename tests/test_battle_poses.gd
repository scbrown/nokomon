extends SceneTree
## Every creature has the five poses of a battle: the .pxl creatures as key frames of
## their own, the player-authored ones by moving the picture that exists.

const POSES: Array[StringName] = [&"windup", &"strike", &"hit", &"instinct", &"spent"]
const AUTHORED: Array[StringName] = [&"ampust", &"srmimilghel"]
## Their key frames are not drawn yet, so their pictures are moved as well.
const WAITING: Array[StringName] = [&"sparchin", &"levinback", &"lambcap", &"ringram", &"galewit"]
const INK := Color("#172422")
## Of the pixels at the edge of a key frame, how many are outline.
const MIN_OUTLINE := 0.88
## Of the pixels of a picture, how many differ between two poses.
const MIN_DIFFERENCE := 0.08

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for creature in ContentCatalog.creatures():
		if AUTHORED.has(creature.id) or WAITING.has(creature.id):
			_test_moved(creature)
		else:
			_test_key_frames(creature)
		_test_shown(creature)
	print("battle poses: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_key_frames(creature: CreatureDefinition) -> void:
	var rest := creature.battle_texture.get_image()
	var seen: Array[Image] = [rest]
	for pose in POSES:
		var what := "%s, %s" % [creature.id, pose]
		_expect(creature.battle_poses.has(pose), "%s: a key frame" % what)
		if not creature.battle_poses.has(pose):
			continue
		var image := (creature.battle_poses[pose] as Texture2D).get_image()
		_expect(image.get_size() == rest.get_size(), "%s: as large as the idle frame" % what)
		_expect(image.get_used_rect().end.y == rest.get_used_rect().end.y, "%s: its feet stay on the ground" % what)
		_expect(_outline(image) >= MIN_OUTLINE, "%s: an outline (%.2f)" % [what, _outline(image)])
		var used := image.get_used_rect()
		for y in range(used.position.y, used.end.y):
			_expect(not image.get_region(Rect2i(0, y, image.get_width(), 1)).is_invisible(), "%s: whole at row %d" % [what, y])
		for other in seen:
			_expect(_difference(image, other) >= MIN_DIFFERENCE, "%s: unlike the others (%.2f)" % [what, _difference(image, other)])
		seen.append(image)
		for point: StringName in [&"head", &"neck"]:
			var rest_point: Variant = AttachmentPoints.point(creature.id, &"idle", 0, point)
			var at: Variant = AttachmentPoints.point(creature.id, pose, 0, point)
			# The guardian wears nothing.
			_expect((at == null) == (rest_point == null), "%s: a place for what it wears" % what)
			if at != null:
				_expect(used.grow(2).has_point(at), "%s: %s is on it" % [what, point])


## There is no pixel in a pose that the picture does not have, and the picture is as it was.
func _test_moved(creature: CreatureDefinition) -> void:
	_expect(creature.battle_poses.is_empty(), "%s stays as it was drawn" % creature.id)
	var picture := creature.battle_texture.get_image()
	var colors := _colors(picture)
	var used := picture.get_used_rect()
	for pose in POSES:
		var what := "%s, %s" % [creature.id, pose]
		var moved := MovedPicture.of(creature.battle_texture, pose)
		var image := moved.texture.get_image()
		var drawn := image.get_used_rect()
		_expect(moved == MovedPicture.of(creature.battle_texture, pose), "%s is made once" % what)
		_expect(drawn.end.y - moved.margin == used.end.y, "%s: its feet stay on the ground" % what)
		_expect(Rect2i(Vector2i.ZERO, image.get_size()).grow(-1).encloses(drawn), "%s: nothing is cut off" % what)
		_expect(drawn.size != used.size, "%s: it moves" % what)
		var strays := 0
		for color: Color in _colors(image):
			strays += int(not colors.has(color))
		_expect(strays == 0, "%s: no new color (%d)" % [what, strays])
		var feet := Vector2(used.position.x + used.size.x / 2, used.end.y)
		_expect(moved.moved(feet) == feet, "%s: it leans over its feet" % what)
		var top := moved.moved(Vector2(feet.x, used.position.y)) + Vector2.ONE * moved.margin
		_expect(absf(top.y - drawn.position.y) <= 1.0, "%s: a point goes with it" % what)
	_expect(_leans(creature, &"strike") < 0 and _leans(creature, &"hit") > 0, "%s strikes forward and is pushed back" % creature.id)
	_expect(creature.battle_texture.get_image().get_data() == picture.get_data(), "%s has not changed" % creature.id)


## How far the top goes to the right.
func _leans(creature: CreatureDefinition, pose: StringName) -> float:
	var used := creature.battle_texture.get_image().get_used_rect()
	var top := Vector2(used.position.x + used.size.x / 2, used.position.y)
	return MovedPicture.of(creature.battle_texture, pose).moved(top).x - top.x


## On the field the feet are at the same place in every pose, on both sides.
func _test_shown(definition: CreatureDefinition) -> void:
	var creature := CreatureInstance.new(definition, 8)
	if AttachmentPoints.point(definition.id, &"idle", 0, &"head") != null:
		creature.wear(&"copper_goggles")
	for side in 2:
		var actor := BattleActor.new(side, Vector2(300, 200))
		root.add_child(actor)
		actor.stand(creature)
		actor.portrait.set_process(false)
		var rest := actor.portrait.texture
		var ground := _ground(actor)
		var worn := actor.portrait.cosmetic_layer.rects().size()
		for pose in POSES:
			actor.hold(pose)
			var what := "%s on side %d, %s" % [definition.id, side, pose]
			_expect(actor.portrait.texture != rest, "%s: shown" % what)
			_expect(absf(_ground(actor) - ground) <= 1.0, "%s: on the ground (%s, %s)" % [what, _ground(actor), ground])
			_expect(actor.portrait.cosmetic_layer.rects().size() == worn, "%s: keeps on what it wears" % what)
			for placed: Array in actor.portrait.cosmetic_layer.rects():
				var zoom := actor.portrait.size.y / actor.portrait.texture.get_height()
				var drawn := Rect2(actor.portrait.texture.get_image().get_used_rect())
				_expect(Rect2(drawn.position * zoom, drawn.size * zoom).intersects(placed[1]), "%s: and has it on the body" % what)
		actor.hold(&"")
		_expect(actor.portrait.texture == rest, "%s stands as before" % definition.id)
		actor.free()


func _ground(actor: BattleActor) -> float:
	var texture := actor.portrait.texture
	var zoom := actor.portrait.size.y / texture.get_height()
	return actor.portrait.position.y + texture.get_image().get_used_rect().end.y * zoom


func _colors(image: Image) -> Dictionary:
	var result := {}
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				result[image.get_pixel(x, y)] = true
	return result


func _outline(image: Image) -> float:
	var edge := 0
	var ink := 0
	var whole := Rect2i(Vector2i.ZERO, image.get_size())
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a == 0.0:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := Vector2i(x, y) + step
				if not whole.has_point(next) or image.get_pixelv(next).a == 0.0:
					edge += 1
					ink += int(image.get_pixel(x, y).is_equal_approx(INK))
					break
	return float(ink) / edge


func _difference(a: Image, b: Image) -> float:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			count += int(a.get_pixel(x, y) != b.get_pixel(x, y))
	return float(count) / (a.get_width() * a.get_height())


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
