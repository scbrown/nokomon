extends SceneTree
## The milliner, played with the keys in the running game with a temporary save: find
## something, give it, wait for the morning, give the finished piece to a friend by name,
## go on from the save. Then every other piece, what can go wrong, an old save and an
## upright window.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Feature := preload("res://src/world/features/milliner.gd")
const Town := preload("res://src/world/features/town_water.gd")
const Buried := preload("res://src/world/features/buried.gd")
const Tarry := preload("res://src/world/features/tarry.gd")
## Where the player stands to talk, below the milliner.
const BEFORE := Feature.FEET + Vector2(0, 36)
const OLD_SAVE := "res://tests/fixtures/save_v2_first.json"

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_milliner_test")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_data()
	await _test_from_bottle_to_friend()
	await _test_the_other_pieces()
	await _test_after_loading()
	await _test_what_is_missing()
	await _test_old_save()
	await _test_upright()
	_folder = null
	print("milliner: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_data() -> void:
	_expect(Millinery.PIECES.size() >= 3 and Millinery.PIECES.size() <= 5, "three to five pieces")
	_expect(Feature.WORDS.keys() == Millinery.PIECES.keys(), "words for each piece")
	for piece in Millinery.PIECES:
		var made := ContentCatalog.item(piece)
		var material := ContentCatalog.item(Millinery.PIECES[piece].material)
		_expect(made.category == InventoryItemDefinition.Category.COSMETICS and made.can_use, "%s can be worn" % piece)
		_expect(AttachmentPoints.accessory_point(piece) in [&"head", &"neck"], "%s has its place on a wearer" % piece)
		_expect(material.category == InventoryItemDefinition.Category.MATERIALS, "%s is a material" % material.id)
		_expect(Feature.FINDS.has(material.id), "%s is found in the world" % material.id)
		_expect(Feature.WORDS[piece].has("short") == Millinery.PIECES[piece].has("also"), "%s: a word for what is missing" % piece)
		for id: String in AttachmentPoints.creature_ids():
			_expect(CreatureInstance.new(ContentCatalog.creature(id), 5).wear(piece), "%s wears the %s" % [id, piece])
	# What decides a battle does not even know that anything is worn.
	for file in ResourceLoader.list_directory("res://src/battle/engine"):
		if file.ends_with(".gd"):
			_expect(not FileAccess.get_file_as_string("res://src/battle/engine/" + file).contains("cosmetic"), "%s counts nothing that is worn" % file)
	for material in Feature.FINDS:
		var place: Vector2 = Feature.FINDS[material].place
		for spawn in ContentCatalog.spawns():
			# The dog may walk through all of the town, but it stays only at these places.
			if spawn.id == Tarry.SPAWN:
				for stop: Vector2 in Tarry.ROUND + Tarry.HOME_ROUND:
					_expect(stop.distance_to(place) > 2 * Feature.FIND_REACH, "%s does not lie where the dog stays" % material)
				continue
			# The cocoons hang at the edge of the grove where the moths live.
			var is_near: bool = spawn.home.grow(-30 if material == &"empty_cocoon" and spawn.creature == &"gloamoth" else 40).has_point(place)
			_expect(not is_near, "%s does not lie where the %s lives" % [material, spawn.id])
		for find: Dictionary in Buried.FINDS:
			_expect(find.place.distance_to(place) > 2 * Feature.FIND_REACH, "%s is apart from what lies buried" % material)
	var by_day: Array = Town.PEOPLE.map(func(id: StringName) -> Vector2: return PeopleDay.PEOPLE[id].way[0])
	for place: Vector2 in by_day + Town.LAMPS:
		_expect(place.distance_to(Feature.FEET) > 80.0, "the milliner has room")
	# It is no part of the story, so the guide says nothing about it.
	for hint: String in StoryGuide.LINES.values():
		for word: String in ["milliner", "hat", "ribbon", "wreath"]:
			_expect(not (" " + hint.to_lower()).contains(" " + word), "no hint names it: " + hint)


## Only keys, from where a new game begins.
func _test_from_bottle_to_friend() -> void:
	await _start()
	var friend := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3, "Button")
	_main.session.add_friend(friend)
	var feature: Feature = _main.world.get_node("Milliner")
	var place: Vector2 = Feature.FINDS[&"bottle_glass"].place
	_expect(feature.mark_over(place - Vector2(0, Feature.FIND_REACH + 6)) == WorldFeature.NOBODY, "no mark from far away")
	await _walk_by_keys(place - Vector2(0, 40))
	_expect(_main.world.mark_place() == place + Feature.MARK, "a mark hangs over the bottles")
	_expect(feature._finds[&"bottle_glass"].visible, "they lie there")
	await _press(KEY_F)
	_expect(_words() == Feature.FINDS[&"bottle_glass"].lines[0], "the player looks at them")
	_expect(_saved_count(&"bottle_glass") == 1, "the glass is saved at once")
	await _finish_talk()
	_expect(not feature._finds[&"bottle_glass"].visible, "and lies there no more")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible, "nothing more to take")

	# Around the house and the table.
	await _walk_by_keys(Vector2(492, place.y))
	await _walk_by_keys(Vector2(492, BEFORE.y))
	await _walk_by_keys(BEFORE)
	_expect(_main.world.mark_place() == WorldArt.over_person(Feature.FEET), "a mark hangs over the milliner")
	await _press(KEY_F)
	for line in Feature.INTRO:
		_expect(_words() == line and _main.dialogue._portrait_frame.visible, "the milliner says who they are")
		await _press(KEY_F)
	_expect(_words() == Feature.OFFER and _options() == [Feature.KEEP, "The green glass"], "a short choice: %s" % [_options()])
	await _press(KEY_F)
	_expect(_words() == Feature.KEPT[0], "the first answer gives nothing away")
	await _press(KEY_F)
	_expect(_count(&"bottle_glass") == 1, "the glass is still there")

	await _moment()
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[&"railway_spectacles"].begin[0], "the milliner takes the glass")
	_expect(_count(&"bottle_glass") == 0 and _saved_count(&"bottle_glass") == 0, "it is gone from the satchel and from the save")
	await _finish_talk()
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[&"railway_spectacles"].busy, "it takes time")
	await _finish_talk()
	_main.session.clock.sleep_until(WorldClock.Part.NIGHT)
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[&"railway_spectacles"].busy, "also at night")
	await _finish_talk()
	_expect(not feature._on_table.visible, "nothing stands on the wooden head")

	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _settle()
	_expect(feature._on_table.visible, "in the morning the piece stands on it")
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[&"railway_spectacles"].ready, "it is done")
	_expect(_saved_count(&"railway_spectacles") == 1, "and saved before the words are over")
	await _finish_talk()
	_expect(not feature._on_table.visible, "the wooden head is bare again")
	_expect(_main.party_screen.visible and _main.party_screen._status.text == "Who wears the Railway Spectacles?", "the player is asked who wears it")
	_expect(not _main.world.player.input_enabled, "the world waits")
	await _choose_card(1)
	_expect(friend.cosmetics == {&"head": &"railway_spectacles"}, "Button wears it")
	_expect(not _main.party_screen.visible and not _main.inventory.visible, "back in the world and not in the satchel")
	_expect(_main.notice.text == "Button now wears the Railway Spectacles.", "and that is said: " + _main.notice.text)
	_expect(_main.world.player.input_enabled, "the player walks on")
	await _moment()
	await _press(KEY_F)
	_expect(_words() == Feature.WORN % ["Button", "Railway Spectacles"], "the milliner has seen it")
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[&"marigold_wreath"].hint, "and tells about something else")
	await _finish_talk()

	# The satchel asks as before, and goes back to itself.
	_main._open_inventory()
	_main._on_item_action_requested(&"railway_spectacles")
	await _press(KEY_ESCAPE)
	_expect(_main.inventory.visible and not _main.party_screen.visible, "whoever began in the satchel is back there")
	_main._close_inventory()
	_stop()


## The other three, in the same game. The second is left in the satchel at first.
func _test_the_other_pieces() -> void:
	await _start()
	var feature: Feature = _main.world.get_node("Milliner")
	_expect(_wearer_of(&"railway_spectacles") == "Button", "after loading Button still wears the spectacles")
	_expect(not feature._finds[&"bottle_glass"].visible, "the bottles are still gone")

	var flowers: Vector2 = Feature.FINDS[&"marsh_marigold"].place + Vector2(0, 30)
	_main.world.place_player(flowers)
	await _press(KEY_F)
	_expect(_words().contains("bees"), "the player hears who needs the flowers")
	await _press(KEY_F)
	_expect(_words() == Feature.FINDS[&"marsh_marigold"].question, "and is asked")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible and _count(&"marsh_marigold") == 0, "they can stay")
	await _moment()
	await _press(KEY_F)
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	_expect(_count(&"marsh_marigold") == 1, "or come along")
	await _finish_talk()
	_expect(feature._finds[&"marsh_marigold"].visible, "some of them stay for the bees")
	_expect(feature._finds[&"marsh_marigold"].texture == WorldArt.generated("find_marigolds_left"), "fewer than before")
	await _make(&"marigold_wreath")
	await _press(KEY_ESCAPE)
	_expect(not _main.party_screen.visible and _count(&"marigold_wreath") == 1, "it may wait in the satchel")
	_expect(_main.notice.text == "It waits in your satchel.", "and that is said")

	for piece: StringName in [&"moth_silk_ribbon", &"antler_badge"]:
		var material: StringName = Millinery.PIECES[piece].material
		var also: StringName = Millinery.PIECES[piece].also
		var before := _count(also)
		await _take(material)
		_expect(feature._finds[material].texture == WorldArt.generated(Feature.FINDS[material].left), "something of it stays: %s" % material)
		await _make(piece)
		_expect(_count(also) == before - Millinery.PIECES[piece].count, "%s needs some of the %s" % [piece, also])
		await _choose_card(1 if piece == &"moth_silk_ribbon" else 0)
		_expect(_main.session.wearer_of(piece) != null, "somebody wears the %s" % piece)
	_main.world.place_player(BEFORE)
	await _press(KEY_F)
	await _press(KEY_F)
	_expect(_words() == Feature.DONE[0], "then the work is done")
	await _finish_talk()
	_stop()


func _test_after_loading() -> void:
	await _start()
	var button := _main.session.party[1]
	_expect(button.cosmetics == {&"head": &"railway_spectacles", &"neck": &"moth_silk_ribbon"}, "Button wears both: %s" % button.cosmetics)
	_expect(_main.session.party[0].cosmetics == {&"neck": &"antler_badge"}, "and the first friend the badge")
	for piece in Millinery.PIECES:
		_expect(_count(piece) == 1, "one %s, kept" % piece)
		_expect(_count(Millinery.PIECES[piece].material) == 0, "and its material is used up")
	for material in Feature.FINDS:
		_main.world.place_player(Feature.FINDS[material].place + Vector2(0, 30))
		var feature: Feature = _main.world.get_node("Milliner")
		_expect(not feature.interact(_main.world.player.position), "no second %s" % material)
	_stop()


## Without copper there is no badge, and the antler is not lost. A game that ends while
## the milliner works goes on with it.
func _test_what_is_missing() -> void:
	_forget_save()
	await _start()
	_main.session.world_state.set_fact(Millinery.MET, true)
	await _take(&"shed_antler")
	_main.session.inventory.remove_item(&"copper_scrap", 16)
	_main.world.place_player(BEFORE)
	await _give_first()
	_expect(_words() == Feature.WORDS[&"antler_badge"].short, "the milliner says what is missing")
	await _finish_talk()
	_expect(_count(&"shed_antler") == 1 and _count(&"copper_scrap") == 2, "and takes nothing")
	_main.session.inventory.add_item(ContentCatalog.item(&"copper_scrap"))
	await _give_first()
	_expect(_words() == Feature.WORDS[&"antler_badge"].begin[0], "with enough of it the work begins")
	await _finish_talk()
	_stop()
	await _start()
	_expect(Millinery.making(_main.session) == &"antler_badge" and not Millinery.is_ready(_main.session), "after loading it is still in work")
	_main.session.clock.advance(WorldClock.DAY_SECONDS)
	_expect(Millinery.is_ready(_main.session), "and is ready the next day without any sleep")
	_stop()


func _test_old_save() -> void:
	_forget_save()
	DirAccess.copy_absolute(OLD_SAVE, _path)
	await _start()
	_expect(_main.save_store.notice.is_empty(), "an old save opens: " + _main.save_store.notice)
	_expect(Millinery.making(_main.session).is_empty() and Millinery.next_to_find(_main.session) == &"railway_spectacles", "nothing has begun there")
	_main.world.place_player(BEFORE)
	await _press(KEY_F)
	_expect(_words() == Feature.INTRO[0], "and the milliner can be met")
	await _finish_talk()
	_stop()


## In a window that is higher than wide the whole choice and the question who wears it fit.
func _test_upright() -> void:
	_forget_save()
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(390, 800)
	await _start()
	for material in Feature.FINDS:
		Millinery.gather(_main.session, material)
	_main.session.world_state.set_fact(Millinery.MET, true)
	_main.world.place_player(BEFORE)
	await _press(KEY_F)
	_expect(_options().size() == 5, "all four can be offered at once")
	var screen := root.get_visible_rect()
	_expect(screen.size.x < screen.size.y, "the window is upright")
	_expect(screen.encloses(_main.dialogue._panel.get_global_rect()), "the choice is on the screen: %s" % _main.dialogue._panel.get_global_rect())
	for button: Button in _main.dialogue._options.get_children():
		_expect(_main.dialogue._panel.get_global_rect().encloses(button.get_global_rect()), "'%s' fits" % button.text)
	await _press(KEY_S)
	await _press(KEY_F)
	await _finish_talk()
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _press(KEY_F)
	_expect(screen.encloses(_main.dialogue._panel.get_global_rect()), "the words are on the screen")
	await _finish_talk()
	_expect(_main.party_screen.visible, "the player is asked here, too")
	for card in _main.party_screen._cards:
		_expect(screen.encloses(card.get_global_rect()), "every card is on the screen")
	await _choose_card(0)
	_expect(_main.session.wearer_of(&"railway_spectacles") != null, "and somebody wears it")
	_stop()


## Find it, by its place.
func _take(material: StringName) -> void:
	_main.world.place_player(Feature.FINDS[material].place + Vector2(0, 30))
	_expect(_main.world.mark_place() == Feature.FINDS[material].place + Feature.MARK, "a mark hangs over the %s" % material)
	await _press(KEY_F)
	_expect(_words() == Feature.FINDS[material].lines[0], "the player looks at the %s" % material)
	await _finish_talk()
	_expect(_count(material) == 1, "%s is in the satchel" % material)


## Give the only material, wait, and hear that it is done.
func _make(piece: StringName) -> void:
	_main.world.place_player(BEFORE)
	await _give_first()
	_expect(_words() == Feature.WORDS[piece].begin[0], "the milliner makes the %s" % piece)
	await _finish_talk()
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _press(KEY_F)
	_expect(_words() == Feature.WORDS[piece].ready, "%s is done" % piece)
	await _finish_talk()
	_expect(_main.party_screen.visible, "who wears the %s?" % piece)


func _give_first() -> void:
	await _press(KEY_F)
	_expect(_options().size() == 2, "one thing to give: %s" % [_options()])
	await _press(KEY_S)
	await _press(KEY_F)


## With the keys that walk, from the first card.
func _choose_card(index: int) -> void:
	for key: Key in [KEY_S, KEY_D, KEY_S, KEY_A]:
		if _main.party_screen._cards[index].has_focus():
			break
		await _press(key)
	_expect(_main.party_screen._cards[index].has_focus(), "the card %d is chosen with the keys" % index)
	await _press(KEY_F)


## First across and then up or down, in a straight line.
func _walk_by_keys(goal: Vector2) -> void:
	for way: Array in [[Vector2.RIGHT, KEY_D, KEY_A], [Vector2.DOWN, KEY_S, KEY_W]]:
		var far: float = (goal - _main.world.player.position).dot(way[0])
		if absf(far) < 6.0:
			continue
		var key: Key = way[1] if far > 0.0 else way[2]
		_hold(key, true)
		for step in 600:
			await physics_frame
			if (goal - _main.world.player.position).dot(way[0]) * signf(far) < 6.0:
				break
		_hold(key, false)
		await _settle()
	_expect(_main.world.player.position.distance_to(goal) < 24.0, "the player walks to %s, and is at %s" % [goal, _main.world.player.position])


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	# What Fernwood proposes for the water is heard already: test_proposals.gd has it.
	Proposals.note_said(&"milliner", _main.session.world_state)
	await _settle()


func _stop() -> void:
	_main.free()


func _forget_save() -> void:
	for file in _folder.get_files():
		_folder.remove(file)


## And a moment passes, after which the same one answers again.
func _finish_talk() -> void:
	for line in 9:
		if not _main.dialogue.visible:
			await _moment()
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame


func _words() -> String:
	return _main.dialogue._message.text if _main.dialogue.visible else ""


func _options() -> Array:
	return _main.dialogue._options.get_children().map(func(button: Button) -> String: return button.text)


func _count(item_id: StringName) -> int:
	var entry := _main.session.inventory.find_entry(item_id)
	return entry.quantity if entry != null else 0


func _saved_count(item_id: StringName) -> int:
	for entry in SaveStore.new(_path).load_save().inventory:
		if entry.definition.id == item_id:
			return entry.quantity
	return 0


func _wearer_of(piece: StringName) -> String:
	var wearer := _main.session.wearer_of(piece)
	return wearer.called() if wearer != null else ""


func _press(code: Key) -> void:
	_hold(code, true)
	_hold(code, false)
	await _settle()


func _hold(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
