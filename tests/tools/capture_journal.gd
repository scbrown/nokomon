extends SceneTree
## Saves pictures of the Field Journal while it is empty, half full and full, into
## an existing folder:
##
##     godot --path . --script res://tests/tools/capture_journal.gd -- <folder> 1280 720
##
## Main is not the current scene here, so no save is touched.

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	var species := FieldJournal.pages()
	await _begin()
	_main.world._camera.position_smoothing_enabled = false
	_main.world.player.position = _main.world.creature_named("Mossling").feet() - Vector2(180, 0)
	await create_timer(2.4).timeout
	await _save("writing")
	_main.free()

	await _begin()
	await _open()
	await _save("empty-1-first-page")
	await _page_of(&"cindervole", "empty-2-unseen")
	await _page_of(&"", "empty-3-decisions")
	_main.free()

	await _begin()
	for id: StringName in [&"mossling", &"srmimilghel", &"cindervole", &"gloamoth"]:
		_see(id)
	_befriend(&"mossling", ["Moss"])
	_battle(&"mossling")
	_main.session.journal.note_watched(&"cindervole")
	_battle(&"srmimilghel")
	_main.session.world_state.set_fact(&"pool_snags_cleared", 3)
	await _open()
	await _page_of(&"mossling", "half-1-full-page")
	await _page_of(&"cindervole", "half-2-watched")
	await _page_of(&"srmimilghel", "half-3-battled")
	await _page_of(&"gloamoth", "half-4-only-seen")
	await _page_of(&"kilnvole", "half-5-unseen")
	await _page_of(&"", "half-6-decisions")
	_main.free()

	# Nobody here has been in a battle.
	await _begin()
	_see(&"mossling")
	_befriend(&"mossling", ["Moss"])
	_main.session.journal.note_watched(&"mossling")
	_main.session.journal.note_travel(_main.session.party, FieldJournal.TRAVEL_SECONDS)
	await _open()
	await _page_of(&"mossling", "travelled")
	_main.free()

	await _begin()
	_see(&"cindervole")
	_main.session.journal.note_hour(&"cindervole", "asleep")
	_main.session.journal.note_hour(&"cindervole", "shelters")
	_see(&"gloamoth")
	_main.session.journal.note_watched(&"gloamoth")
	_main.session.journal.note_hour(&"gloamoth", "gentle")
	await _open()
	await _page_of(&"cindervole", "hours-1-asleep-and-in-the-rain")
	await _page_of(&"gloamoth", "hours-2-gentle-at-night")
	_main.free()

	await _begin()
	for definition in species:
		_see(definition.id)
		_battle(definition.id)
		_main.session.journal.note_watched(definition.id)
		if FieldJournal.can_befriend(definition.id) and definition.id != &"ampust":
			_befriend(definition.id, ["Wick", "Bramble", "Grandmother", "Pip"].slice(0, 1 + definition.id.length() % 4))
	_main.session.world_state.set_fact(&"pool_snags_cleared", 3)
	_main.session.world_state.set_fact(&"guardian_calmed", true)
	_main.session.world_state.set_fact(&"water_goes_to", "pool")
	await _open()
	for index in species.size():
		await _page_of(species[index].id, "full-%02d-%s" % [index + 1, species[index].id])
	await _page_of(&"", "full-%02d-decisions" % (species.size() + 1))
	_main.free()
	quit()


func _begin() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await process_frame


func _open() -> void:
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	await process_frame


func _see(species: StringName) -> void:
	var place := "forest"
	for spawn in ContentCatalog.spawns():
		if spawn.creature == species:
			place = spawn.id
			break
	if species == &"antlermoth":
		place = "hollow"
	_main.session.journal.note_seen(species, place)
	var ways := {
		&"mossling": "came", &"cindervole": "trusted", &"gloamoth": "charged", &"brackenewt": "helped",
		&"antlermoth": "guardian", &"mossbarrow": "grew", &"kilnvole": "grew",
	}
	if species != &"ampust":
		_main.session.journal.note_met(species, ways.get(species, "reached"))


func _battle(species: StringName) -> void:
	var kind := BattleState.Kind.GUARDIAN if species == &"antlermoth" else BattleState.Kind.WILD
	var opponents: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(species), 5)]
	_main.session.journal.note_battle(_main.session.party.slice(0, 1), opponents, kind, "forest")


func _befriend(species: StringName, names: Array) -> void:
	for given_name: String in names:
		var friend := CreatureInstance.new(ContentCatalog.creature(species), 5)
		friend.nickname = given_name
		_main.session.add_friend(friend)
	_main.session.note_friends()


## The page of a species, or of the decisions.
func _page_of(species: StringName, picture_name: String) -> void:
	var journal := _main.journal
	var page := FieldJournal.pages().size()
	for index in FieldJournal.pages().size():
		if FieldJournal.pages()[index].id == species:
			page = index
	journal.turn_to(page)
	await create_timer(0.3).timeout
	await _save(picture_name)


func _save(picture_name: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_folder.path_join(picture_name + ".png"))
	if error != OK:
		push_error("Cannot save %s" % picture_name)
