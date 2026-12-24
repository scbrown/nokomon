extends SceneTree
## Pictures of the water decision in the running game. In town.png, pool.png and
## sluice.png: before, after "to the town", after "back to the pool". Each part
## comes from its own start of the main scene with a temporary save.
##
##     godot --path . --script res://tests/tools/capture_water_decision.gd -- <folder>

const VIEWS := {
	"town": [Rect2i(190, 60, 700, 520), Vector2(680, 510)],
	"pool": [Rect2i(1380, 500, 540, 420), Vector2(1857, 636)],
	"sluice": [Rect2i(2380, 240, 490, 500), Vector2(2721, 582)],
}
const GAP := 12

var _folder: String
var _path: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_water_pictures")
	_path = temporary.get_current_dir().path_join("save.json")
	var parts := {"town": [], "pool": [], "sluice": []}
	for goes_to: String in ["", "town", "pool"]:
		var main := _start()
		if goes_to != "":
			main.session.world_state.set_fact(&"guardian_calmed", true)
			main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
		main.session.save()
		main.free()
		main = _start()
		main.get_node("Interface/Hud").hide()
		for view: String in VIEWS:
			parts[view].append(await _shoot(main, VIEWS[view][0], VIEWS[view][1]))
		main.free()
		DirAccess.remove_absolute(_path)
	for view: String in parts:
		_side_by_side(parts[view]).save_png(_folder.path_join(view + ".png"))
	await _talk()
	temporary = null
	quit()


## The way through the questions, as the player sees it.
func _talk() -> void:
	var main := _start()
	await _visit(main, Vector2(702, 366), "talk-1-mill")
	await _visit(main, Vector2(1860, 660), "talk-2-tracks")
	await _visit(main, Vector2(2490, 520), "talk-3-roots")
	main.session.world_state.set_fact(&"guardian_calmed", true)
	main.world.place_player(Vector2(2721, 582))
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("talk-4-cost")
	for line in 3:
		await _press(KEY_F)
	await _save("talk-5-choose")
	await _press(KEY_F)
	await _save("talk-6-confirm")
	await _press(KEY_S)
	await _press(KEY_F)
	await _save("talk-7-familiar")
	await _press(KEY_F)
	await _save("talk-8-rival")
	main.free()


func _visit(main: Main, place: Vector2, picture: String) -> void:
	main.world.place_player(place)
	await _press(KEY_F)
	await _save(picture)
	while main.dialogue.visible:
		await _press(KEY_F)


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# No opening scene, and light enough to walk into the Hollow.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	return main


func _shoot(main: Main, view: Rect2i, player_at: Vector2) -> Image:
	main.world.place_player(player_at)
	var camera := main.world._camera
	camera.top_level = true
	camera.position = Vector2(view.get_center())
	await _frames()
	var picture := root.get_texture().get_image()
	var corner := Vector2i((main.world.get_global_transform_with_canvas() * Vector2(view.position)).round())
	return picture.get_region(Rect2i(corner, view.size))


func _side_by_side(parts: Array) -> Image:
	var size: Vector2i = parts[0].get_size()
	var sheet := Image.create_empty((size.x + GAP) * parts.size() - GAP, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#172422"))
	for index in parts.size():
		var part: Image = parts[index]
		part.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(part, Rect2i(Vector2i.ZERO, size), Vector2i((size.x + GAP) * index, 0))
	return sheet


func _save(picture: String) -> void:
	await _frames()
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _frames() -> void:
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
