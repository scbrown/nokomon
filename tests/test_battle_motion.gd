extends SceneTree
## How creatures move in battle. Those in ANIMATED have frames of their own, and the two that
## are drawn by hand are moved as they are. What the frames have to look like is in
## workbench/creature_checks.gd and tested by test_battle_poses.gd; here they are played.

const Checks := preload("res://workbench/creature_checks.gd")
## One row for each, so that two people can add to it at the same time.
const ANIMATED: Array[StringName] = [
	&"mossling",
	&"cindervole",
	&"levinback",
	&"galewit",
	&"antlermoth",
	&"mirewarden",
	&"mossbarrow",
	&"ringram",
	&"drovewyrm",
	&"hodmadross",
	&"brackenewt",
	&"tarrier",
	&"gloamoth",
	&"lambcap",
	&"sparchin",
	&"frazel",
	&"kilnvole",
]
const HAND_DRAWN: Array[StringName] = [&"ampust", &"srmimilghel"]
const FOLDER := "res://assets/gen/battle_motion/"
const MOST_BYTES := 1024 * 1024
## The light on Levinback's quills.
const SPARK := Color("#ffd16a")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Settings.shaking_and_flashes = true
	for id in ANIMATED:
		_test_loop(id)
		_test_poses(id)
		_test_calm(id)
	for id in HAND_DRAWN:
		_test_loop(id)
		_test_moved(id)
		_test_calm(id)
	_test_waiting()
	_test_no_two_alike()
	_test_elsewhere()
	_test_calm_light()
	_test_size()
	Settings.shaking_and_flashes = true
	print("battle motion: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _actor(id: StringName, side := BattleState.OPPONENT) -> BattleActor:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), 8)
	if Checks.can_befriend(creature.definition):
		creature.wear(&"bowler_hat")
		creature.wear(&"knitted_scarf")
	var actor := BattleActor.new(side, Vector2(300, 200))
	root.add_child(actor)
	actor.stand(creature)
	# The test tells it how much time has gone by.
	actor.portrait.set_process(false)
	return actor


## A hat and a scarf, on its body. The guardian wears nothing.
func _is_dressed(portrait: CreaturePortrait) -> bool:
	var things := 2 if Checks.can_befriend(portrait._definition) else 0
	return portrait.cosmetic_layer.rects().size() == things and _is_on_body(portrait)


## It stands ready with 4 to 6 frames, one after the other in their own time, in its place
## and with all that it wears.
func _test_loop(id: StringName) -> void:
	for side in 2:
		var actor := _actor(id, side)
		var portrait := actor.portrait
		var first := portrait.texture
		var ground := _ground(actor)
		var seen: Array[Texture2D] = []
		var frames := portrait._frames_playing()
		_expect(frames >= 4 and frames <= 6, "%s: %d frames" % [id, frames])
		for frame in frames:
			_expect(portrait._frame == frame and not seen.has(portrait.texture), "%s: frame %d is shown" % [id, frame])
			seen.append(portrait.texture)
			_expect(absf(_ground(actor) - ground) < 1.0, "%s, frame %d: its feet stay on the ground" % [id, frame])
			_expect(_is_dressed(portrait), "%s, frame %d: wears a hat and a scarf" % [id, frame])
			var seconds := portrait._seconds_of(frame)
			_expect(seconds >= 0.08 and seconds <= 0.25, "%s, frame %d: %.2f seconds" % [id, frame, seconds])
			portrait._process(seconds)
		_expect(portrait.texture == first, "%s: and begins again" % id)
		actor.hide()
		portrait._process(0.3)
		_expect(portrait.texture == first, "%s: a hidden battle waits" % id)
		actor.free()


## A pose is played once and stays at its end. Then the loop begins with its first frame,
## which the last frames of the poses lead to.
func _test_poses(id: StringName) -> void:
	var actor := _actor(id)
	var portrait := actor.portrait
	var ready := portrait.texture
	var motion := portrait._definition.battle_motion
	for pose: StringName in Checks.POSES + [&"back"]:
		portrait._process(0.2)
		actor.hold(pose)
		var last := motion.get_frame_count(pose) - 1
		for frame in last + 1:
			_expect(portrait.texture == motion.get_frame_texture(pose, frame), "%s, %s: frame %d" % [id, pose, frame])
			_expect(_is_dressed(portrait), "%s, %s, frame %d: dressed" % [id, pose, frame])
			portrait._process(motion.get_frame_duration(pose, frame))
		portrait._process(5.0)
		_expect(portrait.texture == motion.get_frame_texture(pose, last), "%s, %s: stays at its end" % [id, pose])
		actor.hold(&"")
		_expect(portrait.texture == ready, "%s stands ready again after %s" % [id, pose])
		if pose != &"back":
			actor.hold(pose, true)
			portrait._process(5.0)
			_expect(portrait.texture == portrait._definition.battle_poses[pose], "%s, %s: the key frame alone" % [id, pose])
			actor.hold(&"")
	actor.free()


## Not one color that the picture does not have.
func _test_moved(id: StringName) -> void:
	var definition := ContentCatalog.creature(id)
	_expect(definition.battle_motion == null and definition.battle_poses.is_empty(), "%s is not drawn again" % id)
	var colors := _colors(definition.battle_texture.get_image())
	for frame in MovedPicture.STANCES[id].size():
		var moved := MovedPicture.standing(definition.battle_texture, id, &"stance", frame)
		var image := moved.texture.get_image()
		_expect(_colors(image).keys().all(func(color: Color) -> bool: return colors.has(color)), "%s, frame %d: no new color" % [id, frame])
		_expect(Rect2i(Vector2i.ZERO, image.get_size()).grow(-1).encloses(image.get_used_rect()), "%s, frame %d: nothing is cut off" % [id, frame])


## With less shaking and flashing it only breathes, and its Instinct stands still.
func _test_calm(id: StringName) -> void:
	Settings.shaking_and_flashes = false
	var actor := _actor(id)
	var portrait := actor.portrait
	_expect(portrait._frames_playing() == 2, "%s: two frames" % id)
	for frame in 2:
		_expect(portrait._seconds_of(frame) >= 0.8, "%s: slowly" % id)
		_expect(_is_dressed(portrait), "%s: dressed" % id)
		portrait._process(portrait._seconds_of(frame))
	actor.hold(&"instinct")
	var shown := portrait.texture
	for time in 10:
		portrait._process(0.2)
		_expect(portrait.texture == shown, "%s: its Instinct does not flicker" % id)
	actor.free()
	Settings.shaking_and_flashes = true


func _test_calm_light() -> void:
	var levinback := ContentCatalog.creature(&"levinback")
	var at_rest := _count(levinback.battle_texture.get_image(), SPARK)
	var brightest := 0
	for frame in levinback.battle_motion.get_frame_count(&"stance"):
		brightest = maxi(brightest, _count(levinback.battle_motion.get_frame_texture(&"stance", frame).get_image(), SPARK))
	for frame in 2:
		var light := _count(levinback.battle_motion.get_frame_texture(&"calm", frame).get_image(), SPARK)
		_expect(light <= at_rest + 4 and light <= brightest - 6, "no spark when it is calm: %d, %d at rest, %d at most" % [light, at_rest, brightest])


## Antlermoth lowers its crown once, waits behind it for as long as nothing happens, and
## stands ready again. Whoever wants less motion sees it wait at once.
func _test_waiting() -> void:
	for moves: bool in [true, false]:
		Settings.shaking_and_flashes = moves
		var actor := _actor(&"antlermoth")
		var portrait := actor.portrait
		var motion := portrait._definition.battle_motion
		var ready := portrait.texture
		actor.take_stance("waiting")
		if moves:
			for frame in motion.get_frame_count(&"lower"):
				_expect(portrait.texture == motion.get_frame_texture(&"lower", frame), "it lowers its crown: frame %d" % frame)
				portrait._process(motion.get_frame_duration(&"lower", frame))
		for round in 2:
			for frame in motion.get_frame_count(&"waiting"):
				_expect(portrait.texture == motion.get_frame_texture(&"waiting", frame), "it waits: frame %d" % frame)
				_expect(motion.get_frame_duration(&"waiting", frame) >= 0.34, "and nothing flickers")
				portrait._process(motion.get_frame_duration(&"waiting", frame))
		actor.hold(&"hit")
		actor.hold(&"")
		_expect(portrait.texture == motion.get_frame_texture(&"waiting", 0), "after a pose it still waits, without going down again")
		actor.take_stance("ready")
		_expect(portrait.texture == ready, "and stands ready again")
		actor.free()
		# Nobody else has frames for it.
		actor = _actor(&"mossling")
		ready = actor.portrait.texture
		actor.take_stance("waiting")
		_expect(actor.portrait.texture == ready, "a Mossling stands as before")
		actor.free()
	Settings.shaking_and_flashes = true


## Each has a rhythm of its own.
func _test_no_two_alike() -> void:
	var rhythms := {}
	for id: StringName in ANIMATED + HAND_DRAWN:
		var actor := _actor(id)
		var rhythm := range(actor.portrait._frames_playing()).map(actor.portrait._seconds_of)
		_expect(not rhythms.has(rhythm), "%s moves like %s" % [id, rhythms.get(rhythm)])
		rhythms[rhythm] = id
		actor.free()


## In the party and in the world it stands as quietly as before.
func _test_elsewhere() -> void:
	for id: StringName in ANIMATED + HAND_DRAWN:
		var portrait := CreaturePortrait.new()
		root.add_child(portrait)
		var definition := ContentCatalog.creature(id)
		portrait.display(definition)
		_expect(portrait.texture == definition.battle_texture, "%s rests outside of a battle" % id)
		portrait.stand_ready()
		_expect(portrait.texture != definition.battle_texture, "%s stands ready in one" % id)
		portrait.display(definition)
		_expect(portrait.texture == definition.battle_texture, "%s rests again" % id)
		portrait.free()


func _test_size() -> void:
	var bytes := 0
	for file in DirAccess.get_files_at(FOLDER):
		if not file.ends_with(".import"):
			bytes += FileAccess.get_file_as_bytes(FOLDER + file).size()
	_expect(bytes > 0 and bytes < MOST_BYTES, "%d bytes in %s" % [bytes, FOLDER])


func _is_on_body(portrait: CreaturePortrait) -> bool:
	var zoom := portrait.size.y / portrait.texture.get_height()
	var used := Rect2(portrait.texture.get_image().get_used_rect())
	return portrait.cosmetic_layer.rects().all(func(placed: Array) -> bool:
		return Rect2(used.position * zoom, used.size * zoom).intersects(placed[1])
	)


func _ground(actor: BattleActor) -> float:
	var texture := actor.portrait.texture
	return actor.portrait.position.y + texture.get_image().get_used_rect().end.y * actor.portrait.size.y / texture.get_height()


func _count(image: Image, wanted: Color) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			count += int(image.get_pixel(x, y).is_equal_approx(wanted))
	return count


func _colors(image: Image) -> Dictionary:
	var result := {}
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				result[image.get_pixel(x, y)] = true
	return result


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
