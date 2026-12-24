extends SceneTree
## Pictures of the milliner, the four finds and everything that is made of them, from the
## running game, into an existing folder (parts: town, finds, upright, worn):
##
##     godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_milliner.gd -- <folder> [part]
##
## Main is not the current scene here, so no save file is touched.

const Feature := preload("res://src/world/features/milliner.gd")
const BEFORE := Feature.FEET + Vector2(0, 36)
const FOREST_FLOOR := Color("#396858")
## The common height of a row of creatures, and the room between two of them.
const ROW := 180.0
const GAP := 18.0
const CLOSE_BY := Vector2(420, 300)

var _main: Main
var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	for part in OS.get_cmdline_user_args().slice(1):
		await call("_" + part)
	quit()


## The person, the talk, the choice, the finished piece and who wears it.
func _town() -> void:
	await _start()
	_main.world.place_player(BEFORE + Vector2(24, 0))
	await _physics(20)
	await _save("1-in-front-of-the-red-house")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("2-the-talk")
	await _finish_talk()
	for material in Feature.FINDS:
		Millinery.gather(_main.session, material)
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_S)
	await _press(KEY_S)
	await _save("3-the-choice")
	await _press(KEY_F)
	await _save("4-the-milliner-takes-it")
	await _finish_talk()
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	_main.session.clock.seconds = 60.0
	await _physics(20)
	await _save("5-ready-in-the-morning")
	await _press(KEY_F)
	await _finish_talk()
	await _press(KEY_S)
	await _press(KEY_D)
	await _save("6-who-wears-it")
	await _press(KEY_F)
	await _physics(20)
	await _save("7-worn")
	for piece in Millinery.PIECES:
		_main.session.world_state.set_fact(Millinery.MAKING, String(piece))
		_main.session.world_state.set_fact(Millinery.SINCE_DAY, 1)
		await _physics(4)
		await _cut_out("on-the-table-" + piece, Feature.TABLE, Vector2(240, 180))


## Before and after, from beside it, and the one question.
func _finds() -> void:
	await _start()
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	for material in Feature.FINDS:
		var place: Vector2 = Feature.FINDS[material].place
		_main.world.place_player(place + Vector2(-48, 6))
		# The familiar waits on the far side, so that it hides nothing.
		var familiar := _main.world.get_node("Familiar")
		familiar.set_physics_process(false)
		familiar.companion.position = place + Vector2(-96, 10)
		await _physics(30)
		await _cut_out("find-%s" % material, place, CLOSE_BY)
		await _press(KEY_F)
		await _save("find-%s-words" % material)
		if Feature.FINDS[material].has("question"):
			await _press(KEY_F)
			await _save("find-%s-question" % material)
			await _press(KEY_S)
		await _finish_talk()
		await _physics(10)
		await _cut_out("find-%s-after" % material, place, CLOSE_BY)


func _upright() -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(390, 800)
	await _start()
	_main.world.place_player(BEFORE)
	await _physics(20)
	await _save("upright-1-town")
	await _press(KEY_F)
	await _save("upright-2-talk")
	await _finish_talk()
	for material in Feature.FINDS:
		Millinery.gather(_main.session, material)
	await _press(KEY_F)
	await _save("upright-3-choice")
	await _press(KEY_S)
	await _press(KEY_F)
	await _finish_talk()
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _press(KEY_F)
	await _finish_talk()
	await _physics(4)
	await _save("upright-4-who-wears-it")


## Every creature in every piece, as large as in the world.
func _worn() -> void:
	for piece in Millinery.PIECES:
		var page := ColorRect.new()
		page.color = FOREST_FLOOR
		page.size = Vector2(1280, 2 * ROW)
		root.add_child(page)
		var place := Vector2(GAP, ROW - GAP)
		for id: String in AttachmentPoints.creature_ids():
			var definition := ContentCatalog.creature(id)
			if definition == null:
				continue
			var friend := CreatureInstance.new(definition, 6)
			friend.wear(piece)
			var guest := ClinicGuest.new(friend)
			var width := guest._used_rect().size.x * guest._pixel_scale() * guest.scale.x
			if place.x + width > page.size.x:
				place = Vector2(GAP, place.y + ROW)
			page.add_child(guest)
			guest.set_physics_process(false)
			guest.stand_at(place + Vector2(width / 2, 0))
			place.x += width + GAP
		await _physics(4)
		await _screen_part("worn-" + piece, Rect2i(Vector2i.ZERO, Vector2i(page.size)))
		page.free()


func _start() -> void:
	if _main != null:
		_main.free()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	for friend: Array in [[&"mossling", "Button"], [&"gloamoth", "Lantern"], [&"brackenewt", "Fern"]]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), 6, friend[1]))
	_main.world._camera.position_smoothing_enabled = false
	await _physics(4)


func _finish_talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _physics(3)


func _physics(steps: int) -> void:
	for step in steps:
		await physics_frame
		await process_frame


func _cut_out(picture: String, place: Vector2, size: Vector2) -> void:
	var middle: Vector2 = _main.world.get_global_transform_with_canvas() * place
	await _screen_part(picture, Rect2i(Rect2(middle - size * Vector2(0.5, 0.75), size)))


func _save(picture: String) -> void:
	await _screen_part(picture, Rect2i(Vector2i.ZERO, root.size))


func _screen_part(picture: String, part: Rect2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(part).save_png(_folder.path_join(picture + ".png"))
