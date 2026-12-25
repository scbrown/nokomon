extends SceneTree
## Pictures from the running game, each time with a new temporary save, into an existing
## folder: how one person of each group is to the player after different histories, the work
## that waits after a decision, and the spread "Who knows you" in the Field Journal.
##
##     godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_remembrance.gd -- <folder> [people] [work] [journal]
##
## Without a name it takes all three.

const HelpingHands := preload("res://src/world/features/helping_hands.gd")

const NOON := 200.0
## The person, and by the name of the history what was done.
const PEOPLE: Dictionary[String, Array] = {
	"farms": [&"farmer", {
		"through": {&"old_path_goes": "through"},
		"around": {&"old_path_goes": "around"},
		"lane": {&"old_path_goes": "lane"},
		"sheaves": {&"old_path_goes": "through", Remembrance.SHEAVES: true},
	}],
	"path": [&"orchardist", {
		"through": {&"old_path_goes": "through"},
		"around": {&"old_path_goes": "around"},
		"lane": {&"old_path_goes": "lane"},
		"herd": {&"old_path_goes": "around", PathDecision.HERD_SEEN_AGAIN: true},
	}],
	"town": [&"elder", {
		"water": {&"water_goes_to": "town"},
		"pool": {&"water_goes_to": "pool"},
		"barrel": {&"water_goes_to": "pool", Remembrance.BARREL: true},
	}],
	"fernwood": [&"milliner", {
		"water": {&"water_goes_to": "town"},
		"pool": {&"water_goes_to": "pool"},
		"tadpoles": {&"water_goes_to": "town", Remembrance.TADPOLES: true},
	}],
}
const WORK: Dictionary[String, StringName] = {
	"work-sheaves": Remembrance.SHEAVES, "work-barrel": Remembrance.BARREL, "work-puddle": Remembrance.TADPOLES,
}
const FROM := 150.0

var _main: Main
var _folder: String
var _saves: DirAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0]
	var wanted := arguments.slice(1)
	_saves = DirAccess.create_temp("nokomon_capture_remembrance")
	if wanted.is_empty() or "people" in wanted:
		await _people()
	if wanted.is_empty() or "work" in wanted:
		await _work()
	if wanted.is_empty() or "journal" in wanted:
		await _journal()
	quit()


func _people() -> void:
	for group in PEOPLE:
		var id: StringName = PEOPLE[group][0]
		var histories: Dictionary = PEOPLE[group][1]
		for history: String in histories:
			await _start(histories[history])
			var remembrance := _main.world.get_node("Remembrance")
			var home: Vector2 = remembrance._place_of(id)
			_main.world.place_player(_beside(home))
			_turn_to(home)
			# They have called, and whoever comes or goes is there.
			await _seconds(2.0)
			_turn_to(remembrance._place_of(id))
			await _seconds(0.3)
			await _save("%s-%s" % [group, history])
			await _hear(id, "%s-%s-says" % [group, history])
			_main.free()


## Up to the line that tells what they remember.
func _hear(id: StringName, picture: String) -> void:
	var place: Vector2 = _main.world.get_node("Remembrance")._place_of(id)
	_main.world.place_player(place + Vector2(0, 36))
	_main.world.player.face("up")
	await _seconds(0.3)
	var feature := _main.world.get_node("Milliner" if id == &"milliner" else "TownWater" if id == &"elder" else "FarmFolk")
	var words := Remembrance.words_of(id, _main.session)
	for time in 2:
		feature.interact(_main.world.player.position)
		for press in 8:
			await _seconds(0.2)
			if not _main.dialogue.visible:
				break
			if _main.dialogue._message.text == words[0]:
				await _seconds(0.5)
				await _save(picture)
				return
			await _press(KEY_F)


func _work() -> void:
	for picture in WORK:
		var work := HelpingHands.WORK[WORK[picture]]
		await _start({StringName(work.after[0]): work.after[1]})
		for creature in _main.world._creatures:
			creature.leave(1000.0)
		_main.world.place_player(_beside(work.place, 48.0))
		_turn_to(work.place)
		await _seconds(1.0)
		await _save(picture)
		_main.free()


func _journal() -> void:
	await _start({&"water_goes_to": "pool", &"old_path_goes": "around", &"nurse_log": "left"})
	await _spread("journal-empty")
	Remembrance.note_told(&"elder", _main.session)
	Remembrance.note_told(&"child", _main.session)
	await _spread("journal-some")
	for id: StringName in [&"farmer", &"farmhand", &"orchardist", &"doctor", &"milliner"]:
		Remembrance.note_told(id, _main.session)
	await _spread("journal-full")
	_main.free()


func _spread(picture: String) -> void:
	_main.journal.open()
	_main.journal.turn_to(_main.journal._neighbors_page())
	_main.journal._show_page()
	await _seconds(0.5)
	await _save(picture)
	_main.journal.hide()


## Where the player can stand, with a free way to that place.
func _beside(place: Vector2, distance := FROM) -> Vector2:
	var remembrance := _main.world.get_node("Remembrance")
	for index in 16:
		var from := place + Vector2.DOWN.rotated(TAU * index / 16.0) * distance
		if not _main.world.is_solid(from) and (distance < FROM or remembrance.is_free(place, from)):
			return from
	return place


func _turn_to(place: Vector2) -> void:
	_main.world.player.face(HerdWalk.facing_along(place - _main.world.player.position))


func _start(facts: Dictionary) -> void:
	for file in _saves.get_files():
		_saves.remove(file)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var state := _main.session.world_state
	# No opening scene.
	for fact: StringName in [FarmsLayout.FOUND, Millinery.MET]:
		state.set_fact(fact, true)
	state.set_fact(&"familiar_name", "Wick")
	for fact: StringName in facts:
		if fact == PathDecision.FACT:
			PathDecision.make(state, facts[fact])
		else:
			state.set_fact(fact, facts[fact])
	_main.session.clock.seconds = NOON
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false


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
