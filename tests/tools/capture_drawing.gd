extends SceneTree
## Plays the same minute of the game and notes a checksum of every single picture:
##
##     xvfb-run -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 \
##         --script res://tests/tools/capture_drawing.gd -- 640x360 <folder> [saving]
##
## With "saving" the game draws only when something has changed, as an exported
## game does. If two versions of the game, or both ways of drawing, give the same
## <folder>/pictures-640x360.txt, then no picture of them differs in any pixel.
## One picture of each scene is saved to look at, and one second of the start menu.
##
## With "count" it only prints how many of the frames of ten seconds are drawn while
## the player stands still, which no other work of the computer can change.

const REST := {"town": Vector2(430, 500), "fernwood": Vector2(1250, 620), "hollow": Vector2(2100, 520)}
const SETTLE := 540
const COUNTED := 600
const STAND := 150
const WALK := 100
## Scene, where the player stands first, and the keys that are held one by one.
const SCENES: Array[Array] = [
	["town", Vector2(430, 500), ["", "move_right", "move_down", ""]],
	["fernwood", Vector2(1250, 620), ["", "move_right", "move_up", ""]],
	["dark-hollow", Vector2(2000, 520), ["", "move_right"]],
	["hollow", Vector2(2000, 520), ["", "move_right", "move_down", ""]],
	["back-in-town", Vector2(700, 600), ["", "move_left", ""]],
]

var _size: Vector2i
var _folder: String
var _lines: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	_size = Vector2i(int(words[0].get_slice("x", 0)), int(words[0].get_slice("x", 1)))
	_folder = words[1]
	OS.low_processor_usage_mode = words.has("saving")
	var temporary := DirAccess.create_temp("nokomon_drawing_pictures")
	var store := SaveStore.new(temporary.get_current_dir().path_join("save.json"))

	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = store
	root.add_child(menu)
	_set_size()
	if words.has("count"):
		await _count("start menu")
	else:
		await _watch("start", 60, true)
	menu.free()

	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = store
	main.session.party.assign([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Moss")])
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	_set_size()
	if words.has("count"):
		await _count_all(main)
		main.free()
		temporary = null
		quit()
		return
	for scene in SCENES:
		if scene[0] == "hollow":
			main.session.world_state.set_fact(&"adaptation_glow", true)
		main.world.place_player(scene[1])
		# Nobody comes near enough to end the walk with an encounter.
		main.world._wild._safe_seconds = 1000.0
		for action: String in scene[2]:
			if not action.is_empty():
				Input.action_press(action)
			await _watch(scene[0], STAND if action.is_empty() else WALK)
			if not action.is_empty():
				Input.action_release(action)
		_save(scene[0])

	main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_FRONT_DOOR - Vector2(0, 40)), "down")
	await _watch("clinic", STAND)
	_save("clinic")
	await _press_menu("pause")
	main.world.place_player(Vector2(1300, 560))
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	await _watch("battle", 300)
	_save("battle")

	FileAccess.open(_folder.path_join("pictures-%dx%d.txt" % [_size.x, _size.y]), FileAccess.WRITE).store_string("\n".join(_lines) + "\n")
	print("drawing: %d pictures, %d drawn" % [_lines.size(), Engine.get_frames_drawn()])
	main.free()
	temporary = null
	quit()


## The game allows no window as small as a phone's, but a browser does.
func _set_size() -> void:
	root.min_size = Vector2i.ZERO
	root.size = _size


func _count_all(main: Main) -> void:
	main.session.world_state.set_fact(&"adaptation_glow", true)
	for place: String in REST:
		main.world.place_player(REST[place])
		main.world._wild._safe_seconds = 1000.0
		await _frames(SETTLE)
		await _count(place)
	main.world.place_player(REST.town)
	await _frames(SETTLE)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(30)
	await _count("pause menu")


func _count(scene: String) -> void:
	var before := Engine.get_frames_drawn()
	await _frames(COUNTED)
	print("| %s | %d x %d | %d of %d |" % [scene, _size.x, _size.y, Engine.get_frames_drawn() - before, COUNTED])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


## Open the menu and close it again, as Escape does.
func _press_menu(scene: String) -> void:
	for watched: String in [scene, "after-" + scene]:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = KEY_ESCAPE
			event.pressed = pressed
			Input.parse_input_event(event)
			await _watch(watched, 30)
		_save(watched)


## Look at the window in every frame, whether it was drawn anew or not.
func _watch(scene: String, frames: int, keep := false) -> void:
	for frame in frames:
		await process_frame
		var image := root.get_texture().get_image()
		_lines.append("%s %d %s" % [scene, _lines.size(), _checksum(image)])
		if keep:
			_save("%s-%02d" % [scene, frame])


func _checksum(image: Image) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(image.get_data())
	return context.finish().hex_encode()


func _save(place: String) -> void:
	root.get_texture().get_image().save_png(_folder.path_join("%s-%dx%d.png" % [place, _size.x, _size.y]))
