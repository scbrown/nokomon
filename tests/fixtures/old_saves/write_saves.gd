extends SceneTree
## Lets an older version of the game play itself and keeps what it saves. It is copied into a
## checkout of that version and runs there, see README.md. The game of today never uses it.
##
##     godot --headless --fixed-fps 60 --path OLD --script res://tests/write_saves.gd -- FOLDER STEPS [SAVE]
##
## STEPS are steps of tests/play/story.gd or places.gd, with commas between them. They begin with
## "menu" for a new game or with "open" for SAVE. After every step that is done, and at every
## picture on the way, the game saves with its own code, and a copy goes to FOLDER.

const PLACES := "res://tests/places.gd"


class Writer:
	extends "res://tests/play/player.gd"
	var folder: String

	func report(what: Dictionary) -> void:
		if what.has("result") or what.has("finding") or what.has("battle"):
			print(JSON.stringify(what))

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)

	func take(moment := "") -> void:
		await super.take(moment)
		_keep(_step + ("-" + moment if not moment.is_empty() else ""))

	func _run(step: Dictionary) -> void:
		await super._run(step)
		if story.results.get(step.id) == "done":
			_keep(step.id)

	func _keep(name: String) -> void:
		if hands.main != null and (hands.main.session.in_battle or not hands.main.session.save()):
			return
		if FileAccess.file_exists(save_path):
			DirAccess.copy_absolute(save_path, folder.path_join(name.replace(" ", "_") + ".json"))


## Its own list of steps in place of that of a whole way.
class Chosen:
	extends "res://tests/play/story.gd"
	var chosen: PackedStringArray
	var _places: RefCounted

	func steps(part: String) -> Array[Dictionary]:
		var known := {"open": _step("open", "Go on with a saved game", 60, [], _open)}
		var whole := {}
		for way: String in ["all", "farms", "tracks", "water"]:
			player.order.way = way
			for step: Dictionary in super.steps(part):
				whole[step.id] = step
		for answer: String in ["around", "through", "lane"]:
			player.order.answer = answer
			for step: Dictionary in super.steps("path"):
				whole[step.id] = step
		known.merge(whole)
		if ResourceLoader.exists(PLACES):
			_places = load(PLACES).new()
			for step: Dictionary in _places.steps(player):
				known[step.id] = step
		var result: Array[Dictionary] = []
		for id in chosen:
			known[id].needs = []
			result.append(known[id])
		return result

	func _open() -> String:
		var problem: String = await _start_game("Continue")
		await player.hands.finish_talking()
		return problem


var _folder: DirAccess


func _initialize() -> void:
	_play.call_deferred()


func _play() -> void:
	var words := OS.get_cmdline_user_args()
	# Without a window it is small, and then a herd that passes counts as out of sight.
	root.size = Vector2i(1280, 720)
	_folder = DirAccess.create_temp("nokomon_old_saves")
	var path := _folder.get_current_dir().path_join("save.json")
	if words.size() > 2:
		DirAccess.copy_absolute(words[2], path)
	var menu: Node = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(path)
	change_scene_to_node(menu)
	await scene_changed
	var player := Writer.new()
	player.order = {"part": "story"}
	player.folder = words[0]
	player.save_path = path
	root.add_child(player)
	player.hands = player.Hands.new(self)
	player.mind = player.BattleMind.new(player.hands)
	player.hands.on_battle = player._fight
	player.hands.on_seen = func() -> void: pass
	player.hands.on_move_choice = player._choose_move
	# Only newer players ask for these.
	for silent: String in ["on_mark", "on_unmarked", "on_glance"]:
		if silent in player.hands:
			player.hands.set(silent, func() -> void: pass)
	player.mind.on_line = func() -> void: pass
	var story := Chosen.new(player)
	story.chosen = words[1].split(",")
	player.story = story
	for step in story.steps("story"):
		await player._run(step)
	quit()
