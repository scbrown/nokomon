extends SceneTree
## Pictures from the running game, each time with a new temporary save, into an existing
## folder: everybody at the farms at noon, at night and in the rain, what the familiar does by
## itself since each decision, and what three people think of it.
##
##     godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_habits.gd -- <folder> [creatures] [familiar] [talk]
##
## Without a name it takes all three.

const HERE: Array[String] = ["Sparchin", "Levinback", "Lambcap", "Ringram", "Galewit", "Hodmadross"]
## Day and seconds.
const MOMENTS: Dictionary[String, Vector2] = {
	"noon": Vector2(1, 200), "dusk": Vector2(2, 380), "night": Vector2(1, 590), "rain": Vector2(2, 130),
}
const FAR_OFF := Vector2(60, 330)
## Seconds until everybody is where they sleep or sit.
const WALKS := 12.0
## The answer, the hour, and where the player rests.
const HABITS: Dictionary[String, Array] = {
	"familiar-stream": [WaterDecision.TOWN, "noon", Vector2(840, 402)],
	"familiar-pool": [WaterDecision.POOL, "noon", Vector2(1860, 800)],
	"familiar-gateway": [PathDecision.THROUGH, "dusk", FarmsLayout.CORNER + Vector2(550, 484) * 3],
	"familiar-stakes": [PathDecision.AROUND, "dusk", FarmsLayout.CORNER + Vector2(476, 290) * 3],
	"familiar-lane": [PathDecision.LANE, "noon", FarmsLayout.CORNER + Vector2(484, 610) * 3],
}

var _main: Main
var _folder: String
var _saves: DirAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0]
	var wanted := arguments.slice(1)
	_saves = DirAccess.create_temp("nokomon_capture_habits")
	if wanted.is_empty() or "creatures" in wanted:
		await _creatures()
	if wanted.is_empty() or "familiar" in wanted:
		await _habits()
	if wanted.is_empty() or "talk" in wanted:
		await _talk()
	quit()


## The player stands far off, so that nobody minds them, and the view is on the creature.
func _creatures() -> void:
	await _start("", "noon")
	for moment in MOMENTS:
		_main.world.place_player(FarmsLayout.at(FAR_OFF))
		_set_time(MOMENTS[moment])
		await _seconds(WALKS)
		for id in HERE:
			var creature: VisibleCreature = _main.world._wild.get_node(id)
			_main.world._camera.offset = creature.feet() - _main.world.player.position
			await _seconds(0.3)
			await _save("%s-%s" % [id.to_lower(), moment])
		_main.world._camera.offset = Vector2.ZERO
	_main.free()


func _habits() -> void:
	for picture in HABITS:
		var case: Array = HABITS[picture]
		await _start(case[0], case[1])
		_main.world.place_player(case[2])
		await _seconds(7.0)
		await _save(picture)
		_main.free()


func _talk() -> void:
	for count: int in [3, Familiar.MARKS.size()]:
		await _start("", "noon")
		for fact: StringName in Familiar.MARKS.values().slice(0, count):
			_main.session.world_state.set_fact(fact, true)
		var town := _main.world.get_node("TownWater")
		for id in Wondering.WORDS:
			_main.world.place_player(town.place_of(id) + Vector2(0, 42))
			_main.world.player.face("up")
			await _seconds(0.5)
			var words := Wondering.words_of(id, _main.session.world_state)
			await _press(KEY_F)
			while _main.dialogue.visible and _main.dialogue._message.text != words[0]:
				await _press(KEY_F)
			await _seconds(0.5)
			await _save("talk-%s-%d" % [id, count])
			while _main.dialogue.visible:
				await _press(KEY_F)
		_main.free()


func _start(answer: String, moment: String) -> void:
	for file in _saves.get_files():
		_saves.remove(file)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	# No opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	if answer in PathDecision.ANSWERS:
		PathDecision.make(facts, answer)
		facts.set_fact(PathDecision.HERD_SEEN_AGAIN, true)
	elif not answer.is_empty():
		facts.set_fact(WaterDecision.FACT, answer)
	_main.session.clock.day = int(MOMENTS[moment].x)
	_main.session.clock.seconds = MOMENTS[moment].y
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false


func _set_time(moment: Vector2) -> void:
	_main.session.clock.day = int(moment.x)
	_main.session.clock.seconds = moment.y
	_main.session.clock.turned.emit()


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
	for tick in ceili(seconds * 60):
		await physics_frame


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	# Without a window there is nothing to save, but everything before it has run.
	if DisplayServer.get_name() == "headless":
		print(picture)
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
