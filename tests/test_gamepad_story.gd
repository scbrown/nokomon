extends SceneTree
## The whole first story with a gamepad alone in a window of 1280 x 800, the screen of
## a handheld: from the start menu to the closing scene, then saved in the pause menu,
## left and continued. Nothing but gamepad events may reach the game.
##
##     godot --path . --script res://tests/test_gamepad_story.gd
##
## With a folder as argument, and a display, it also saves a picture of every step:
##
##     godot --path . --script res://tests/test_gamepad_story.gd -- <folder>

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIZE := Vector2i(1280, 800)
## Steps of tests/play/story.gd that only train or look around, left out to save time.
## With a folder for pictures nothing is left out.
const LEFT_OUT: Array[String] = [
	"town_before", "milliner", "four_moves", "learn_move", "evolve", "trampled", "six_species", "pond", "swim", "across", "stone",
	"evening", "back", "homeward", "night", "rain", "fitting", "pool_life", "town_after", "pool_after", "farm_folk",
	"glide", "bank", "slag", "snail", "snail_joins", "sounds",
	"boulder", "log", "graves", "seventh", "laid", "over", "far_stone", "fen_back", "wader", "written", "tree", "turns", "ditch",
]
const MUST_BE_DONE: Array[String] = [
	"menu", "familiar", "mossling", "name_friend", "dress", "satchel", "keys", "journal", "two_fit", "heal", "clinic_room", "brackenewt",
	"glow", "full_party", "corin", "hollow", "antlermoth", "decide", "farms", "save", "kept",
]


class PadPlayer:
	extends "res://tests/play/player.gd"
	var folder := ""
	var told: Array[Dictionary] = []

	func report(what: Dictionary) -> void:
		if what.has("png"):
			if not folder.is_empty():
				var file := FileAccess.open(folder.path_join(what.picture + ".png"), FileAccess.WRITE)
				file.store_buffer(Marshalls.base64_to_raw(what.png))
			return
		told.append(what)
		if what.has("result") or what.has("finding"):
			print("%s %s" % [what.get("result", "finding"), what.get("finding", "%s, %d s %s" % [what.step, what.get("seconds", 0), what.get("note", "")])])

	func see() -> Image:
		if not folder.is_empty():
			return await super()
		# Without a display there are no pictures. The story compares some from before
		# and after the decision, which must differ.
		await hands.frame()
		var image := Image.create(8, 8, false, Image.FORMAT_RGB8)
		image.fill(Color.BLACK if result_of("decide") == "never tried" else Color.WHITE)
		return image

	func result_of(step: String) -> String:
		for what in told:
			if what.get("step") == step and what.has("result"):
				return "%s %s" % [what.result, what.note]
		return "never tried"


var failures := 0
var _others: Dictionary[String, bool] = {}
var _gamepad_events := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = SIZE
	root.window_input.connect(_note_event)
	var temporary := DirAccess.create_temp("nokomon_gamepad_story")
	var path := temporary.get_current_dir().path_join("save.json")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(path)
	change_scene_to_node(menu)
	await scene_changed

	var player := PadPlayer.new()
	var folders := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return word != SteadyClock.STEADY)
	player.folder = "" if folders.is_empty() else folders[0]
	player.save_path = path
	player.order = {"part": "story", "gamepad": true, "leave_out": LEFT_OUT if player.folder.is_empty() else []}
	root.add_child(player)
	RenderingServer.render_loop_enabled = false
	await player.play_steps()
	player.order = {
		"part": "restart", "gamepad": true, "state": player.state(), "is_saved": player.result_of("save").begins_with("done"),
	}
	await player.play_steps()

	for step in MUST_BE_DONE:
		_expect(player.result_of(step).begins_with("done"), "%s: %s" % [step, player.result_of(step)])
	var closing := player._shown.keys().filter(func(shown: String) -> bool: return shown.begins_with("decide"))
	_expect(closing.size() == 3, "the closing scene shows the town, the pool and the party: %s" % [closing])
	for what in player.told:
		_expect(not what.has("finding") or not "cut off" in what.finding, "nothing is cut off: %s" % what)
	_expect(root.get_visible_rect().size == Vector2(SIZE), "one unit of the interface is one pixel: %s" % root.get_visible_rect())
	_expect(_gamepad_events > 1000, "the gamepad was used: %d events" % _gamepad_events)
	_expect(_others.is_empty(), "nothing but the gamepad: %s" % [_others.keys()])
	_expect(Prompts.device == Prompts.Device.GAMEPAD, "and the prompts are for it")
	RenderingServer.render_loop_enabled = true
	player.free()
	current_scene.free()
	temporary = null
	print("Story with a gamepad: %d failure(s), %d events." % [failures, _gamepad_events])
	quit(1 if failures else 0)


func _note_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_gamepad_events += 1
	else:
		_others[event.get_class()] = true


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
