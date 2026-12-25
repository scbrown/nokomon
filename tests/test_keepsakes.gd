extends SceneTree
## The four things to wear that are given or found on the way, in the running
## game with a temporary save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const KEEPSAKES: Array[StringName] = [&"bowler_hat", &"knitted_scarf", &"straw_boater", &"brass_bell_collar"]

var failures := 0
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_keepsakes_test")
	_path = _folder.get_current_dir().path_join("save.json")
	var main := await _start()
	var feature := main.world.get_node("Keepsakes")
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
	_expect(feature.KEEPSAKES.size() == KEEPSAKES.size(), "four keepsakes")
	for keepsake: Dictionary in feature.KEEPSAKES:
		var item_id: StringName = keepsake.item
		_expect(KEEPSAKES.has(item_id) and ContentCatalog.item(item_id) != null, "%s is a known item" % item_id)
		_expect(main.session.inventory.find_entry(item_id) == null, "a new satchel does not hold the %s" % item_id)
		var is_gift: bool = keepsake.has("person")
		var place: Vector2 = PeopleDay.PEOPLE[StringName(keepsake.person)].way[0] if is_gift else keepsake.place
		for spawn in ContentCatalog.spawns():
			_expect(is_gift or not spawn.home.grow(40).has_point(place), "%s does not lie where the %s lives" % [item_id, spawn.id])
		var newcomer: Vector2 = main.world.get_node("PoolWater").NEWCOMER_PLACE
		_expect(place.distance_to(newcomer) > 2 * feature.REACH, "nor where a new one moves in")
		main.world.place_player(place - Vector2(feature.REACH + 6, 0))
		await _press()
		_expect(main.session.inventory.find_entry(item_id) == null, "%s is out of reach" % item_id)
		# Somebody else may stand ahead there and answer.
		for line in 9:
			if main.dialogue.visible:
				await _press()
		_expect(not main.dialogue.visible, "and whoever answers comes to an end")

		main.world.place_player(place + Vector2(0, 40))
		if is_gift:
			var friend: CreatureInstance = main.session.party.pop_back()
			await _press()
			_expect(main.dialogue._message.text != keepsake.lines[0], "no gift before there is a friend")
			await _press()
			_expect(main.session.inventory.find_entry(item_id) == null, "the %s waits" % item_id)
			main.session.party.append(friend)
		var is_find: bool = feature._finds.has(item_id)
		_expect(is_find != is_gift, "%s lies there or is given" % item_id)
		_expect(not is_find or feature._finds[item_id].visible, "%s can be seen" % item_id)
		await _press()
		_expect(main.dialogue.visible and main.dialogue._message.text == keepsake.lines[0], "%s has a story" % item_id)
		_expect(main.session.inventory.find_entry(item_id).quantity == 1, "%s is in the satchel" % item_id)
		_expect(_saved_quantity(item_id) == 1, "%s is saved" % item_id)
		_expect(not is_find or not feature._finds[item_id].visible, "%s no longer lies there" % item_id)
		for line in keepsake.lines.size():
			await _press()
		_expect(main.dialogue._speaker.text == "Satchel", "the game says what it is for")
		await _press()
		_expect(not main.dialogue.visible, "and that is all")

		await _press()
		_expect(main.dialogue.visible == is_gift, "only a person has more to say")
		if main.dialogue.visible:
			_expect(not keepsake.lines.has(main.dialogue._message.text), "something else")
			await _press()
		_expect(main.session.inventory.find_entry(item_id).quantity == 1, "no second %s" % item_id)
	main.free()

	main = await _start()
	feature = main.world.get_node("Keepsakes")
	for item_id in KEEPSAKES:
		_expect(main.session.inventory.find_entry(item_id).quantity == 1, "%s is kept" % item_id)
		_expect(not feature._finds.has(item_id) or not feature._finds[item_id].visible, "%s does not come back" % item_id)
	main.free()
	await _test_silent_porter()
	_folder = null
	print("keepsakes: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Whoever says nothing to the player gives nothing either: after the three went down the
## line the porter is silent first, then gives the bowler, then speaks of it.
func _test_silent_porter() -> void:
	DirAccess.remove_absolute(_path)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	PathDecision.make(main.session.world_state, PathDecision.THROUGH)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
	var town := main.world.get_node("TownWater")
	var silence := Remembrance.silence_of(&"porter", main.session)
	_expect(not silence.is_empty(), "the porter is disappointed")
	var said := await _talk(main, town.place_of(&"porter"))
	_expect(said == PackedStringArray([silence]), "the porter says nothing at first: %s" % [said])
	_expect(main.session.inventory.find_entry(&"bowler_hat") == null, "and gives nothing then")
	said = await _talk(main, town.place_of(&"porter"))
	_expect(said.size() > 0 and said[0] == main.world.get_node("Keepsakes").KEEPSAKES[0].lines[0], "then gives the bowler: %s" % [said])
	_expect(main.session.inventory.find_entry(&"bowler_hat") != null, "which is in the satchel")
	said = await _talk(main, town.place_of(&"porter"))
	_expect(town.PATH_LINES["porter"][PathDecision.THROUGH] in said, "and then speaks of the old path: %s" % [said])
	main.free()


## Speaks to whoever stands there, and returns all that is said.
func _talk(main: Main, place: Vector2) -> PackedStringArray:
	main.world.place_player(place + Vector2(0, 40))
	await _press()
	var lines: PackedStringArray = []
	for line in 20:
		if not main.dialogue.visible:
			break
		lines.append(main.dialogue._message.text)
		await _press()
	return lines


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	return main


func _saved_quantity(item_id: StringName) -> int:
	for entry in SaveStore.new(_path).load_save().inventory:
		if entry.definition.id == item_id:
			return entry.quantity
	return 0


func _press() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
