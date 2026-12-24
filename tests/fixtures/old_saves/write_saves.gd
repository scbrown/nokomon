extends SceneTree
## Lets an older version of the game play itself and keeps what it saves. It is copied into a
## checkout of that version and runs there, see README.md. The game of today never uses it.
##
##     godot --headless --fixed-fps 60 --path OLD --script res://tests/write_saves.gd -- FOLDER WAY [ANSWER SAVE]
##
## WAY is a way of tests/play/story.gd, or "places" for the steps of places.gd. After every step
## that is done, and at every picture on the way, the game saves with its own code, and a copy
## goes to FOLDER.


class Writer:
	extends "res://tests/play/player.gd"
	var folder: String
	var prefix: String
	var extra: RefCounted

	func report(what: Dictionary) -> void:
		if what.has("result") or what.has("finding"):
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
			DirAccess.copy_absolute(save_path, folder.path_join("%s_%s.json" % [prefix, name]))


var _folder: DirAccess


func _initialize() -> void:
	_play.call_deferred()


func _play() -> void:
	var words := OS.get_cmdline_user_args()
	_folder = DirAccess.create_temp("nokomon_old_saves")
	var path := _folder.get_current_dir().path_join("save.json")
	if words.size() > 3:
		DirAccess.copy_absolute(words[3], path)
	var menu: Node = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(path)
	change_scene_to_node(menu)
	await scene_changed
	var player := Writer.new()
	var way := words[1]
	player.order = {"part": "path", "answer": words[2]} if way == "path" else {"part": "story", "way": way}
	if way == "places" or way == "rest":
		player.order.way = "all"
	player.folder = words[0]
	player.prefix = way if way != "path" else way + "_" + words[2]
	player.save_path = path
	root.add_child(player)
	if way == "places" or way == "rest":
		player.order.until = "familiar"
		if way == "rest":
			player.order.leave_out = ["menu", "familiar"]
			player.order.until = "town_before"
		var places: RefCounted = load("res://tests/places.gd").new()
		await places.play(player, way == "rest")
	else:
		await player.play_steps()
	print("%s: %s" % [way, player.story.results])
	quit()
