extends SceneTree
## Pictures of the farms from the running game, with a temporary save, into an existing
## folder. Give the size of the window to Godot:
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_farms.gd -- <folder> [map]
##
## With "map" it draws the whole place in both states of the old path instead.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

## Picture, where the player stands in source pixels from the corner of the farms, where
## they look, and whether they press the key there.
const VIEWS: Array[Array] = [
	["2-farmyard", Vector2(880, 270), "up", false],
	["3-farmer", Vector2(856, 254), "up", true],
	["4-hay", Vector2(1090, 262), "up", true],
	["5-windmill", Vector2(122, 288), "up", true],
	["6-old-path", Vector2(516, 360), "up", true],
	["7-crossing", Vector2(1072, 380), "down", false],
	["8-split-oak", Vector2(836, 654), "up", true],
	["9-mushroom-ring", Vector2(1100, 684), "right", true],
	["10-orchard", Vector2(236, 684), "up", true],
	["11-gate", Vector2(488, 502), "down", true],
	["12-plough", Vector2(740, 200), "left", false],
]

var _main: Main
var _folder: String
var _saves: DirAccess


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var arguments := DrawSeldom.words()
	_folder = arguments[0]
	if arguments.size() > 1:
		await _map()
		quit()
		return
	_saves = DirAccess.create_temp("nokomon_capture_farms")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	# No opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false
	_main.world.place_player(Vector2(120, 456))
	await _save("0-way-out-of-town")
	Input.action_press("move_left")
	while not ExplorationWorld.is_at_farms(_main.world.player.position):
		await process_frame
	Input.action_release("move_left")
	await _seconds(0.6)
	await _save("1-arrival")
	await _talk()
	_main.session.party[0].current_hp = 5
	for view in VIEWS:
		_main.world.place_player(FarmsLayout.at(view[1]))
		_main.world.player.face(view[2])
		await _seconds(1.2)
		if view[3]:
			await _press(KEY_F)
			await _seconds(0.3)
		await _save(view[0])
		# The first answer changes nothing.
		await _talk()
	_main.world.place_player(FarmsLayout.at(Vector2(1100, 640)))
	_battle()
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await _save("13-battle")
	quit()


func _battle() -> void:
	_main.world.start_encounter(_main.world.creature_named("Ringram"))


func _map() -> void:
	var size := Vector2i(FarmsLayout.SIZE) / ExplorationWorld.PIXEL
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = size
	for open: bool in [false, true]:
		var scenery := FarmScenery.new(FarmsLayout.place(), not open, open)
		var frame := Node2D.new()
		frame.scale = Vector2.ONE / ExplorationWorld.PIXEL
		frame.y_sort_enabled = true
		frame.add_child(scenery)
		root.add_child(frame)
		await _save("map-open" if open else "map-closed")
		frame.free()


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
