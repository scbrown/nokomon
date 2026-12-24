extends SceneTree
## What has room now: words beside the buttons, an outfit, somebody who talks, the upright
## pages and lists, the smallest window and the closing scene. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_room.gd -- <folder> [part ...]
##
## The parts are words, outfit, talk, journal, satchel, party and closing. It asks only for
## what the game had before too, so it also makes the pictures from before.

const PHONE := Vector2i(390, 800)
const FLAT_PHONE := Vector2i(844, 390)
const SMALLEST := Vector2i(360, 640)
const WIDE := Vector2i(1280, 720)
const SMALLEST_WIDE := Vector2i(640, 360)

var _folder := ""
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var parts := Array(OS.get_cmdline_user_args())
	_folder = parts.pop_front()
	root.min_size = Vector2i.ZERO
	for part: String in ["words", "talk", "outfit", "journal", "satchel", "party", "closing"]:
		if not parts.is_empty() and not part in parts:
			continue
		_main = load("res://src/main/main.tscn").instantiate()
		_main.session.world_state.set_fact(&"familiar_name", "Pip")
		root.add_child(_main)
		_main.world._camera.position_smoothing_enabled = false
		await _frames(5)
		await call("_" + part)
		Prompts.use_device(Prompts.Device.KEYS, self)
		_main.free()
	quit()


func _words() -> void:
	Prompts.use_device(Prompts.Device.TOUCH, self)
	_main.world._wild.set_physics_process(false)
	_main.session.world_state.set_fact(KeyLine.USED, (1 << KeyLine.KEYS.size()) - 1)
	var burrow := _main.world.get_node("Burrow")
	for size: Vector2i in [PHONE, SMALLEST, FLAT_PHONE]:
		await _resize(size)
		_main.world.place_player(Vector2(912, 600))
		burrow._stuck = true
		burrow._watched = burrow.WATCH_SECONDS
		await _save("words-burrow", size)
		burrow._leave_alone()
		# The lower edge of the world, where the words have the least room.
		_main.world.place_player(Vector2(1245, 1040))
		_main.world.get_node("Footprints")._words.say("Too quick. It ducks back into the moss, but it has not gone far.", _main.world.player.position)
		await _save("words-moss", size)
		_main.world.get_node("Footprints")._words.be_quiet()


func _talk() -> void:
	await _resize(WIDE)
	_main.world._wild.set_physics_process(false)
	for who: Array in [
		["corin", _main.world.get_node("Rival")._corin.position], ["child", Vector2(576, 408)],
		["farmer", _person("Farmer")],
	]:
		_main.world.place_player(who[1] + Vector2(0, 27))
		_main.world.player._facing = "up"
		await _frames(30)
		_main.world.try_interact()
		await _save("talk-" + who[0], WIDE)
		_main.dialogue._answered.emit(-1)
		while _main.dialogue.visible:
			_main.dialogue._answered.emit(0)
			await process_frame


func _person(person: String) -> Vector2:
	return (_main.world.get_node("FarmFolk").get_node(person) as Node2D).global_position


func _outfit() -> void:
	_dress()
	for size: Vector2i in [WIDE, PHONE, SMALLEST, SMALLEST_WIDE]:
		await _resize(size)
		for chosen: Array in [["mossling", 1], ["ampust", 0], ["familiar", PartyScreen.FAMILIAR]]:
			_main.party_screen.open_party()
			_main._update_player_input()
			_main.party_screen._select(chosen[1])
			_main.party_screen._open_outfit()
			await _save("outfit-" + chosen[0], size)
			if chosen[1] == 1:
				_main.party_screen._choose_accessory(1)
				await _save("outfit-neck", size)
	_main._close_party()


func _dress() -> void:
	var session := _main.session
	for species: StringName in [&"mossling", &"brackenewt", &"srmimilghel", &"cindervole", &"kilnvole"]:
		session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 6))
	for item: StringName in [&"straw_boater", &"brass_bell_collar", &"bowler_hat", &"knitted_scarf"]:
		if ContentCatalog.item(item) != null:
			session.inventory.add_item(ContentCatalog.item(item), 1)
	session.dress(session.party[1], &"copper_goggles")
	session.dress(session.party[1], &"green_neckerchief")


func _journal() -> void:
	var journal := _main.session.journal
	for species in FieldJournal.pages():
		journal.note_battle([] as Array[CreatureInstance], [CreatureInstance.new(species, 5)] as Array[CreatureInstance], BattleState.Kind.WILD, &"forest")
	_dress()
	for size: Vector2i in [PHONE, SMALLEST]:
		await _resize(size)
		_main.journal.open()
		_main._update_player_input()
		for page: Array in [["mossling", &"mossling"], ["ampust", &"ampust"], ["antlermoth", &"antlermoth"]]:
			_main.journal.turn_to(_main.journal._species.find(ContentCatalog.creature(page[1])))
			await _save("journal-" + page[0], size)
		_main.journal.hide()
	# And with everything known that fills a page.
	for known: String in [FieldJournal.WATCHED, FieldJournal.BATTLED, FieldJournal.FRIEND, FieldJournal.SHELTERED, FieldJournal.HOURS_SEEN % "asleep"]:
		_main.session.world_state.set_fact(known + "mossling", true)
	_main.journal.open()
	_main.journal.turn_to(_main.journal._species.find(ContentCatalog.creature(&"mossling")))
	_main.journal._show_page()
	await _save("journal-full", SMALLEST)
	_main.journal.hide()


func _satchel() -> void:
	for size: Vector2i in [PHONE, SMALLEST]:
		await _resize(size)
		_main._open_inventory()
		for category: Array in [["tools", 0], ["cosmetics", 3]]:
			_main.inventory._on_category_pressed(InventoryScreen.CATEGORIES[category[1]])
			await _save("satchel-" + category[0], size)
		_main._close_inventory()


func _party() -> void:
	await _resize(SMALLEST)
	_main.party_screen.open_party()
	await _save("party-one", SMALLEST)
	_dress()
	_main.party_screen.open_party()
	for chosen: Array in [["mossling", 1], ["familiar", PartyScreen.FAMILIAR]]:
		_main.party_screen._select(chosen[1])
		await _save("party-" + chosen[0], SMALLEST)
	_main._close_party()


func _closing() -> void:
	var session := _main.session
	for water: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for size: Vector2i in [WIDE, PHONE, SMALLEST_WIDE, Vector2i(700, 1000), Vector2i(1280, 800)]:
			await _resize(size)
			session.world_state._facts.erase(WaterDecision.FACT)
			session.world_state.set_fact(WaterDecision.FACT, water)
			await _until(func() -> bool: return _main.dialogue.visible)
			_main.dialogue._answered.emit(-1)
			await _until(func() -> bool: return _main.dialogue.visible and _main.dialogue._speaker.text == "The pool")
			await _frames(60)
			await _save("closing-pool-" + water, size)
			while not _main.world.player.input_enabled or _main.dialogue.has_node("../Closing"):
				_main.dialogue._answered.emit(-1)
				await process_frame


func _until(check: Callable) -> void:
	while not check.call():
		await process_frame


func _resize(size: Vector2i) -> void:
	root.size = size
	await _frames(8)


func _save(picture: String, size: Vector2i) -> void:
	await _frames(45)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [_folder, picture, size.x, size.y])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
