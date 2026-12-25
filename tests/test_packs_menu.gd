extends SceneTree
## The list of packs in the start menu, by keys, gamepad, mouse and touch, sideways and upright;
## and the game that goes on from there with and without them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const CREATURE := "res://src/data/creatures/mossling.tres"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(390, 844)]
const LONG := "WWW Mossy Pack Of Winter"

var failures := 0
var _path: String
var _menu: StartMenu


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_packs_menu_test")
	_path = folder.get_current_dir().path_join("save.json")
	var attack: int = load(CREATURE).attack
	await _test_empty()
	await _test_ways(attack)
	await _test_rooms()
	await _test_game()
	Packs.look_again()
	while not Packs.all().is_empty():
		Packs.remove(Packs.all()[0])
	_expect(load(CREATURE).attack == attack, "at the end all is as it was")
	Sound.fall_silent()
	folder = null
	print("packs menu: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _test_empty() -> void:
	await _open_menu()
	await _choose(StartMenu.SETTINGS, _key.bind(KEY_S), _key.bind(KEY_F))
	_expect(_menu._list.has_option(MenuList.SOUND) and _menu._list.has_option(MenuList.SHAKING), "sound and shaking are in the settings")
	await _choose(StartMenu.PACKS, _key.bind(KEY_S), _key.bind(KEY_F))
	_expect(_menu._message.text == PacksPage.NO_PACKS and _menu._list.has_option(PacksPage.ADD), "no packs yet, and how to add one")
	await _key(KEY_ESCAPE)
	_expect(_menu._list.selected_option() == StartMenu.PACKS, "Escape goes back to the settings")
	await _key(KEY_ESCAPE)
	_expect(_menu._list.selected_option() == StartMenu.SETTINGS, "and to the first page")


## The whole way with each device.
func _test_ways(attack: int) -> void:
	for id: String in ["red", "blue"]:
		var file := _path.get_base_dir().path_join(id + ".nokopack")
		_write(file, _pack(id, attack + (3 if id == "red" else 5)))
		root.files_dropped.emit(PackedStringArray([file]))
		await _settle()
		_expect(_menu._packs.visible and _menu._packs._name.text == id, "a file that is dropped on the game is added, and shown")
	var creature: CreatureDefinition = load(CREATURE)
	_expect(creature.attack == attack + 5, "both are on")
	for way: Array in [
		["keys", _key.bind(KEY_S), _key.bind(KEY_F), _key.bind(KEY_ESCAPE)],
		["gamepad", _pad.bind(JOY_BUTTON_DPAD_DOWN), _pad.bind(JOY_BUTTON_A), _pad.bind(JOY_BUTTON_B)],
		["touch", Callable(), Callable(), _touch.bind(PacksPage.BACK)],
	]:
		await _open_menu()
		for page: StringName in [StartMenu.SETTINGS, StartMenu.PACKS, &"pack_1"]:
			await _choose(page, way[1], way[2])
		_expect(_menu._packs.visible and _menu._message.text == PacksPage.WINS % "red", "%s: the page says who wins: %s" % [way[0], _menu._message.text])
		await _choose(PacksPage.TURN, way[1], way[2])
		_expect(creature.attack == attack + 3 and _menu._list.option_text(PacksPage.TURN).ends_with("Off"), "%s: off" % way[0])
		_expect(_menu._list.selected_option() == PacksPage.TURN, "%s: the same button is still chosen" % way[0])
		await _choose(PacksPage.TURN, way[1], way[2])
		_expect(creature.attack == attack + 5, "%s: on" % way[0])
		await _choose(PacksPage.EARLIER, way[1], way[2])
		_expect(creature.attack == attack + 3 and _menu._message.text == PacksPage.LOSES % "red", "%s: earlier, and the other one wins" % way[0])
		await _choose(PacksPage.LATER, way[1], way[2])
		_expect(creature.attack == attack + 5, "%s: later again" % way[0])
		await _choose(PacksPage.REMOVE, way[1], way[2])
		_expect(_menu._list.selected_option() == PacksPage.KEEP, "%s: it asks first, the careful answer on top" % way[0])
		await _choose(PacksPage.KEEP, way[1], way[2])
		await way[3].call()
		_expect(not _menu._packs.visible and _menu._list.option_text(&"pack_1") == "2  blue   On", "%s: back to all: %s" % [way[0], _menu._list.option_text(&"pack_1")])
	await _choose(&"pack_1", _key.bind(KEY_S), _key.bind(KEY_F))
	await _choose(PacksPage.REMOVE, _key.bind(KEY_S), _key.bind(KEY_F))
	await _choose(PacksPage.REMOVE_NOW, _key.bind(KEY_S), _key.bind(KEY_F))
	_expect(creature.attack == attack + 3 and Packs.all().size() == 1, "removed")
	var wrong := _path.get_base_dir().path_join("wrong.nokopack")
	_write(wrong, "x")
	root.files_dropped.emit(PackedStringArray([wrong]))
	await _settle()
	_expect(_menu._message.text == PackFile.NO_PACK and Packs.all().size() == 1, "what is no pack is refused with a word")


## Everything has room in both arrangements, also with many packs and long words.
func _test_rooms() -> void:
	for index in 6:
		var pack: Dictionary = JSON.parse_string(_pack("long-%d" % index, 20))
		pack.merge({"name": LONG, "by": LONG, "about": "word ".repeat(40), "made_for": LONG, "picture": _png(256)}, true)
		_expect(Packs.add(JSON.stringify(pack).to_utf8_buffer()).problem.is_empty(), "a pack with long words")
	_write(Packs.folder().path_join("broken file with a very long name.nokopack"), "{")
	for size in SIZES:
		root.size = size
		await _open_menu()
		_menu._show_settings()
		await _expect_room("%s: settings" % size)
		_menu._on_picked(StartMenu.PACKS)
		var seen := {}
		for page in 4:
			await _expect_room("%s: list %d" % [size, page])
			for id in _menu._list._buttons:
				seen[id] = true
			if page < 3:
				_menu._on_picked(PacksPage.MORE)
		_expect(seen.size() == 8 + 3, "%s: every pack can be reached: %d" % [size, seen.size()])
		for index in Packs.all().size():
			_menu._packs._show_all()
			_menu._packs.pick(StringName(PacksPage.PACK % index))
			await _expect_room("%s: page of pack %d" % [size, index])
			if Packs.all()[index].problem.is_empty():
				_menu._on_picked(PacksPage.REMOVE)
				await _expect_room("%s: remove pack %d" % [size, index])
	root.size = SIZES[0]
	await _settle()


func _expect_room(what: String) -> void:
	await _settle()
	var window := root.get_visible_rect()
	var column := (_menu._list.get_parent().get_parent().get_parent() as Control).get_global_rect()
	_expect(window.encloses(column), "%s: the menu is inside: %s in %s" % [what, column, window])
	_expect(column.size.x <= StartMenu.WIDTH, "%s: and not wider than ever: %s" % [what, column.size.x])
	if _menu._packs.visible:
		_expect(window.encloses(_menu._packs.get_global_rect()), "%s: the card is inside: %s in %s" % [what, _menu._packs.get_global_rect(), window])


## A game that was saved with a pack goes on without it, and says so.
func _test_game() -> void:
	while not Packs.all().is_empty():
		Packs.remove(Packs.all()[0])
	var pack := Packs.add(_pack("red", 77).to_utf8_buffer())
	await _open_menu()
	var save := SaveData.new()
	save.party = [CreatureInstance.new(load(CREATURE), 5)] as Array[CreatureInstance]
	save.region = ExplorationWorld.REGION_ID
	save.player_position = Vector2(1400, 610)
	save.world.set_fact(&"familiar_name", "Wick")
	save.packs = Packs.names_on()
	_menu.store.write(save)
	for is_on: bool in [true, false]:
		Packs.turn(pack, is_on)
		await _open_menu()
		_menu._on_picked(StartMenu.CONTINUE)
		await _settle()
		var main := current_scene as Main
		_expect(main != null and main.session.party[0].definition.attack == (77 if is_on else load(CREATURE).attack), "the game goes on")
		_expect(main.notice.text == ("Welcome back. Your journey continues." if is_on else "Welcome back. The pack red is not on now."), "and says what is missing: " + main.notice.text)
		change_scene_to_node(Node.new())
		await _settle()


func _open_menu() -> void:
	_menu = load("res://src/ui/start/start_menu.tscn").instantiate()
	_menu.store = SaveStore.new(_path)
	change_scene_to_node(_menu)
	await _settle()


## Go to this option with the device, and press it. Without a way down it is touched.
func _choose(id: StringName, down: Callable, press: Callable) -> void:
	if not down.is_valid():
		await _touch(id)
		return
	for step in 8:
		if _menu._list.selected_option() == id:
			await press.call()
			return
		await down.call()
	_expect(false, "%s cannot be reached" % id)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _touch(id: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * _menu._list._buttons[id].get_global_rect().get_center()
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


static func _pack(id: String, attack: int) -> String:
	return JSON.stringify({"nokopack": 1, "id": id, "name": id, "changes": [{"do": "set", "path": CREATURE, "property": "attack", "value": attack}]})


static func _png(side: int) -> String:
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	return Marshalls.raw_to_base64(image.save_png_to_buffer())


static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
