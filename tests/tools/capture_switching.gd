extends SceneTree
## Pictures of what a player sees of a change of places in a battle, in the running game with
## a temporary save: once in a wide window and once in one that is held upright.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- <folder> 1280 720
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- <folder> 720 1280
##
## Corin sends Clinker against Water and calls him back, as in tests/test_switching_screen.gd.

var _folder: String
var _shape: String
var _main: Main
var _screen: BattleScreen
var _taken := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(int(args[1]), int(args[2]))
	_shape = "upright" if root.size.y > root.size.x else "wide"
	var temporary := DirAccess.create_temp("switching_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 8, "Puddle")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	var friends: Array[CreatureInstance] = [newt, CreatureInstance.new(ContentCatalog.creature(&"mossling"), 8, "Button")]
	var rivals: Array[CreatureInstance] = [
		CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 12, "Clinker"),
		CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 6, "Lantern"),
	]
	_screen.fight(friends, rivals, BattleState.Kind.RIVAL, _main.session.inventory)
	await _until_menu()
	await _save("will-be-called-back")
	_screen._open_techniques()
	await _save("what-punishes-it")
	_screen._chosen.emit(BattleAction.use_move(&"undertow"))
	await _until_line("Puddle uses Undertow. It")
	await _save("struck-before-it-leaves")
	await _until_line("The opponent's Lantern comes in fresh.")
	await _save("the-next-comes-in-fresh")
	await _until_menu()
	(_screen.menu.get_node("Switch") as BattleButton).grab_focus()
	await _save("what-switch-does")
	_screen._chosen.emit(BattleAction.switch_to(1))
	await _until_menu()
	await _save("a-fresh-friend")
	_main.free()
	quit()


func _until_menu() -> void:
	while _screen.menu.get_child_count() == 0 or _screen._settling > 0.0:
		await process_frame


func _until_line(start: String) -> void:
	while not _screen._label_of(_screen._message).text.begins_with(start):
		await process_frame


func _save(picture_name: String) -> void:
	_taken += 1
	# Until the creature that has just come in has landed.
	for frame in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _folder.path_join("%s-%d-%s.png" % [_shape, _taken, picture_name])
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Cannot save %s" % path)
