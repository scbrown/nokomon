extends SceneTree
## Saves pictures of what the Field Journal says about the temper of a species, how rare it
## is and where it lives, into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_tempers.gd -- <folder> 1280 720
##
## Main is not the current scene here, so no save is touched.

## One of each temper, and the one with the longest words about where it lives.
const PAGES: Array[StringName] = [&"cindervole", &"gloamoth", &"tarrier", &"sparchin", &"ampust"]

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await process_frame
	var journal := _main.session.journal
	for id in PAGES:
		if id != &"ampust":
			journal.note_seen(id, _spawn_of(id))
			journal.note_met(id, "reached")
			journal.note_watched(id)
			_battle(id, FieldJournal.BATTLES_TO_KNOW - 1)
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	await process_frame
	await _page_of(&"cindervole", "1-two-battles")
	for id in PAGES:
		_battle(id, 1)
	for index in PAGES.size():
		await _page_of(PAGES[index], "%d-%s" % [index + 2, PAGES[index]])
	_main.free()
	quit()


func _spawn_of(species: StringName) -> String:
	for spawn in ContentCatalog.spawns():
		if spawn.creature == species:
			return spawn.id
	return "forest"


func _battle(species: StringName, times: int) -> void:
	for count in times:
		_main.session.journal.note_battle(
			_main.session.party.slice(0, 1), [CreatureInstance.new(ContentCatalog.creature(species), 5)],
			BattleState.Kind.WILD, "forest"
		)


func _page_of(species: StringName, picture_name: String) -> void:
	_main.journal.turn_to(FieldJournal.pages().find(ContentCatalog.creature(species)))
	_main.journal._show_page()
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_folder.path_join(picture_name + ".png"))
	if error != OK:
		push_error("Cannot save %s" % picture_name)
