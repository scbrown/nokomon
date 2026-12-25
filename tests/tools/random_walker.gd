extends SceneTree
## Plays the running game with random keys, buttons and clicks, closes it at
## random moments and starts it again. It looks for engine errors, a player who
## cannot go on, menus that do not keep the player still, and a save that does not
## load again as it was.
##
##     godot --headless --path . --fixed-fps 60 --script res://tests/tools/random_walker.gd -- [seed] [inputs]
##
## With --fixed-fps the same seed gives the same play. Every fault is printed with
## the episode, the number of the input and the last inputs before it. The save
## is a temporary one. Exits with 1 if there was a fault.

const DEFAULT_SEED := 1
const DEFAULT_INPUTS := 4000
## So many inputs, about, until the game is closed.
const EPISODE_INPUTS := 80
## So many frames without anything on the screen that takes keys, and the player
## still held: nothing in the game takes that long.
const HELD_FRAMES := 240
## So many frames of sensible keys must bring the player back to walking. Whole
## battles are played in them.
const WAY_BACK_FRAMES := 30000
const WALK_FRAMES := 12

const MOVES: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D]
const KEYS: Array[Key] = [
	KEY_F, KEY_F, KEY_F, KEY_F, KEY_F, KEY_F, KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_P, KEY_ESCAPE,
	KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_E, KEY_BACKSPACE, KEY_B,
]
const BUTTONS: Array[JoyButton] = [
	JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
]

## Where an episode begins: the facts of the world, the party as species and level,
## how many wait in the sanctuary, and the place. The first is a new game.
const BEGINNINGS: Array[Dictionary] = [
	{},
	{"at": Vector2(1100, 470), "party": {"ampust": 5}},
	{"at": Vector2(1014, 560), "party": {"ampust": 14, "mossling": 9}, "facts": {"befriended_mossling": true}},
	{"at": Vector2(1014, 560), "party": {"ampust": 5, "mossling": 3}, "facts": {"befriended_mossling": true}},
	{"at": Vector2(1014, 560), "party": {"ampust": 20, "mirewarden": 20}, "facts": {"adaptation_glow": true, "guardian_calmed": true}},
	{"at": Vector2(1660, 850), "party": {"ampust": 6}},
	{"at": Vector2(1660, 850), "party": {"ampust": 6, "mossling": 6, "gloamoth": 7, "cindervole": 7, "srmimilghel": 7, "kilnvole": 9}, "facts": {"pool_snags_cleared": 2}},
	{"at": Vector2(1656, 480), "party": {"ampust": 7, "cindervole": 7}},
	{"at": Vector2(2340, 512), "party": {"ampust": 20, "gloamoth": 19}, "facts": {"adaptation_glow": true, "rival_beaten": true}},
	{"at": Vector2(2340, 512), "party": {"ampust": 4}, "facts": {"adaptation_glow": true}},
	{"at": Vector2(2700, 560), "party": {"ampust": 9, "brackenewt": 8}, "facts": {"adaptation_glow": true, "guardian_calmed": true, "brackenewt_joined": true, "pool_snags_cleared": 3}},
	{"at": Vector2(1512, 890), "party": {"ampust": 9}, "facts": {"adaptation_glow": true, "guardian_calmed": true, "water_goes_to": "pool"}},
	{"at": FarmsLayout.CORNER + Vector2(3270, 1690), "party": {"ampust": 9, "mossling": 8}, "facts": {"farms_found": true}},
	{"at": Vector2(735, 360), "party": {"ampust": 9, "mossling": 7}, "facts": {"adaptation_glow": true, "guardian_calmed": true, "water_goes_to": "town", "mill_treat_ready": true}},
	{"at": Vector2(634, 812), "party": {"ampust": 5, "mossling": 5, "gloamoth": 7, "cindervole": 7, "srmimilghel": 7, "kilnvole": 9}, "sanctuary": 3, "hurt": true},
	{"at": Vector2(840, 560), "party": {"ampust": 5}, "sanctuary": 2},
	{"at": Vector2(1670, 330), "party": {"ampust": 1, "mossling": 1}, "hurt": true},
	{"at": Vector2(954, 780), "party": {"ampust": 5}, "facts": {"burrow_stones_cleared": 1}},
	{"at": Vector2(1335, 330), "party": {"ampust": 6, "mossling": 5}, "facts": {"burrow_stones_cleared": 2, "adaptation_burrow": true, "tunnel_open": true}, "hurt": true},
	{"at": IcehouseInside.DOOR, "party": {"ampust": 6}, "facts": {"adaptation_glow": true}},
	{"at": Vector2(369, 915), "party": {"ampust": 6, "mossling": 5}, "facts": {"milliner_met": true, "milliner_making": "railway_spectacles", "milliner_since_day": 0}},
]


## Counts what the engine complains about.
class ErrorCounter:
	extends Logger
	var found: PackedStringArray = []

	func _log_error(
		function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]
	) -> void:
		if type != ErrorType.ERROR_TYPE_WARNING:
			found.append("%s (%s:%d in %s)" % [rationale if not rationale.is_empty() else code, file, line, function])


var faults := 0
var _random := RandomNumberGenerator.new()
var _errors := ErrorCounter.new()
var _path: String
var _inputs := 0
var _episode := 0
var _last: PackedStringArray = []
var _held: Array[Key] = []
var _held_frames := 0
## What was on the screen, and how often; so nobody mistakes standing still for a
## good result.
var _seen: Dictionary[String, int] = {}
var _was_shown: Dictionary[String, bool] = {}
## The same fault again and again is told once in an episode.
var _told: PackedStringArray = []


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var random_seed := int(arguments[0]) if arguments.size() > 0 else DEFAULT_SEED
	var wanted := int(arguments[1]) if arguments.size() > 1 else DEFAULT_INPUTS
	_random.seed = random_seed
	var folder := DirAccess.create_temp("nokomon_random_walk")
	_path = folder.get_current_dir().path_join("save.json")
	while _inputs < wanted:
		await _play_episode()
	current_scene.free()
	folder = null
	_seen.sort()
	print("random walk: saw %s" % JSON.stringify(_seen))
	print("random walk: seed %d, %d inputs in %d games, %d fault(s)" % [random_seed, _inputs, _episode, faults])
	quit(1 if faults else 0)


## One beginning, played, closed at some moment, and begun again from its save.
func _play_episode() -> void:
	_told.clear()
	_last.clear()
	_write_beginning(BEGINNINGS[_episode % BEGINNINGS.size()])
	_episode += 1
	await _open_game()
	if _random.randf() < 0.7:
		# Most beginnings are beside somebody.
		_send_key(KEY_F)
	for part in 2:
		for index in _random.randi_range(EPISODE_INPUTS / 4, EPISODE_INPUTS * 3 / 4):
			await _press_something()
		# Now and then a battle or a talk comes to its end before it goes on.
		if current_scene is Main and _random.randf() < 0.6:
			await _go_back_to_walking()
	await _close_and_compare()
	await _open_game()
	await _go_back_to_walking()


# --- Starting and closing -----------------------------------------------------


func _write_beginning(beginning: Dictionary) -> void:
	for file in DirAccess.get_files_at(_path.get_base_dir()):
		DirAccess.remove_absolute(_path.get_base_dir().path_join(file))
	if beginning.is_empty():
		return
	var save := SaveData.new()
	for species: String in beginning.party:
		save.party.append(CreatureInstance.new(ContentCatalog.creature(StringName(species)), beginning.party[species]))
	for index in beginning.get("sanctuary", 0):
		save.sanctuary.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3 + index))
	if beginning.get("hurt", false):
		for creature in save.party:
			creature.current_hp = 1
	save.world.set_fact(&"familiar_name", "Wick")
	for fact: String in beginning.get("facts", {}):
		save.world.set_fact(StringName(fact), beginning.facts[fact])
	for item: StringName in InventoryScreen.STARTING_QUANTITIES:
		save.inventory.append(InventoryEntry.new(ContentCatalog.item(item), InventoryScreen.STARTING_QUANTITIES[item]))
	save.region = ExplorationWorld.REGION_ID
	save.player_position = beginning.at
	SaveStore.new(_path).write(save)


## Through the start menu, as a player does.
func _open_game() -> void:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(_path)
	change_scene_to_node(menu)
	await _frames(3)
	_expect(menu.store.notice.is_empty(), "the save does not load: " + menu.store.notice)
	_send_key(KEY_ENTER)
	await _frames(3)
	_expect(current_scene is Main, "the game does not start")


## Close the game now, whatever it does, and look at the save that is left.
func _close_and_compare() -> void:
	_release_keys()
	current_scene.free()
	await _frames(2)
	if not FileAccess.file_exists(_path):
		return
	var text := FileAccess.get_file_as_string(_path)
	var store := SaveStore.new(_path)
	var save := store.load_save()
	if save == null:
		_fault("the save does not load again: " + store.notice)
	else:
		_expect(
			JSON.parse_string(JSON.stringify(save.encode())) == JSON.parse_string(text),
			"the save is not the same after loading"
		)


# --- Random inputs ------------------------------------------------------------


func _press_something() -> void:
	_inputs += 1
	if current_scene is StartMenu:
		_press_in_start_menu()
		await _frames(3)
		return
	var choices := _choices()
	if not choices.is_empty() and _random.randf() < 0.4:
		# Or the first choice would be taken nearly every time.
		_click_at((choices[_random.randi_range(0, choices.size() - 1)] as Button).get_global_rect().get_center())
		await _frames(_random.randi_range(1, 24))
		return
	match _random.randi_range(0, 19):
		0, 1, 2, 3, 4, 5:
			_walk_somewhere()
		6:
			_release_keys()
		7:
			_click()
		8, 9, 10:
			_send_button(BUTTONS[_random.randi_range(0, BUTTONS.size() - 1)])
		11:
			# Two in the same moment.
			_send_key(KEYS[_random.randi_range(0, KEYS.size() - 1)])
			_send_key(KEYS[_random.randi_range(0, KEYS.size() - 1)])
		_:
			_send_key(KEYS[_random.randi_range(0, KEYS.size() - 1)])
	await _frames(_random.randi_range(1, 24))


## Everything but Quit, which would end this script.
func _press_in_start_menu() -> void:
	var list := (current_scene as StartMenu)._list
	if list._buttons.keys()[list._selected()] == StartMenu.QUIT:
		_send_key(KEY_DOWN)
	else:
		_send_key([KEY_DOWN, KEY_UP, KEY_ENTER, KEY_ENTER, KEY_ESCAPE][_random.randi_range(0, 4)])


func _walk_somewhere() -> void:
	_release_keys()
	for index in _random.randi_range(1, 2):
		var code := MOVES[_random.randi_range(0, 3)]
		if not _held.has(code):
			_held.append(code)
			_send(_key_event(code, true), "hold " + OS.get_keycode_string(code))


func _release_keys() -> void:
	for code in _held:
		Input.parse_input_event(_key_event(code, false))
	_held.clear()


func _click() -> void:
	# Half of them hit a button.
	var place := Vector2(_random.randf(), _random.randf()) * root.get_visible_rect().size
	var buttons := root.find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.is_visible_in_tree()
	)
	if not buttons.is_empty() and _random.randf() < 0.5:
		place = (buttons[_random.randi_range(0, buttons.size() - 1)] as Button).get_global_rect().get_center()
	_click_at(place)


## What a battle or a talk asks the player to choose from.
func _choices() -> Array[Node]:
	var main := current_scene as Main
	if main == null:
		return []
	var choices := main.dialogue._options.get_children() if main.dialogue.visible else main.battle.menu.get_children()
	return choices.filter(func(choice: Node) -> bool: return choice is Button)


func _click_at(place: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * place
		event.global_position = event.position
		event.pressed = pressed
		_send(event, "click %s" % place.round() if pressed else "")


func _send_key(code: Key) -> void:
	_send(_key_event(code, true), OS.get_keycode_string(code))
	_send(_key_event(code, false), "")


func _send_button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		_send(event, "pad %d" % button if pressed else "")


func _key_event(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	if pressed and code >= KEY_A and code <= KEY_Z:
		event.unicode = code + 32
	return event


func _send(event: InputEvent, label: String) -> void:
	Input.parse_input_event(event)
	if not label.is_empty():
		_last.append(label)
		_last = _last.slice(-12)


# --- What must always be true -------------------------------------------------


func _frames(count: int) -> void:
	for index in count:
		await process_frame
		_look()


func _look() -> void:
	for error in _errors.found:
		_fault("engine error: " + error)
	_errors.found.clear()
	var main := current_scene as Main
	if main == null or not main.is_node_ready():
		return
	_note_what_is_shown(main)
	var walks := main.world.player.input_enabled
	_expect(not (walks and (main._is_covered() or main.pause.visible)), "the player walks behind a menu")
	_held_frames = 0 if walks or _takes_keys(main) else _held_frames + 1
	_expect(_held_frames < HELD_FRAMES, "the player is held and nothing takes a key")
	if walks:
		_expect(main.session.next_fighter() != null, "nobody in the party can battle")
	var friends := main.session.party + main.session.sanctuary
	for creature in friends:
		_expect(friends.count(creature) == 1, "a friend is in two places")
	_expect(main.session.party.size() in range(1, GameSession.MAX_PARTY_SIZE + 1), "size of the party")


func _note_what_is_shown(main: Main) -> void:
	var result := String(main.battle.state.result()) if main.battle.state != null else ""
	var shown := {
		"battle": main.battle.visible, "progress": main.progress.visible, "talk": main.dialogue.visible,
		"satchel": main.inventory.visible, "journal": main.journal.visible, "party": main.party_screen.visible,
		"pause": main.pause.visible,
		"naming": _is_naming(main), "closing scene": main.has_node("Interface/Closing"),
		"indoors": ClinicInside.area_at(main.world.player.position) != ClinicInside.Area.OUTSIDE,
		"battle won": result == "won", "battle lost": result == "lost",
		"battle withdrawn": result == "withdrawn", "battle befriended": result == "befriended",
	}
	for thing: String in shown:
		if shown[thing] and not _was_shown.get(thing, false):
			_seen[thing] = _seen.get(thing, 0) + 1
		_was_shown[thing] = shown[thing]


func _takes_keys(main: Main) -> bool:
	return main._is_covered() or main.pause.visible or _is_naming(main)


func _is_naming(main: Main) -> bool:
	return main.get_node("Interface").get_children().any(func(node: Node) -> bool: return node is NamingBox and node.visible)


## Sensible keys only: every talk, menu and battle must come to an end, and then
## the player can walk.
func _go_back_to_walking() -> void:
	_release_keys()
	var frames := 0
	while not _is_free():
		if frames > WAY_BACK_FRAMES:
			_fault("the player does not get back to walking")
			return
		var main := current_scene as Main
		if (
			main.pause.visible or main.inventory.visible or main.journal.visible
			or main.party_screen.visible and not main.dialogue.visible
		):
			_send_key(KEY_ESCAPE)
		else:
			if _is_naming(main):
				# A letter also moves on to Done, wherever the cursor was left.
				_send_key(KEY_A)
			var focused := root.gui_get_focus_owner() as BaseButton
			if focused != null and focused.disabled:
				# The switch menu starts at the one that is in, who cannot come in.
				_send_key([KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN][_random.randi_range(0, 3)])
			_send_key(KEY_ENTER)
		# A name or a choice that must not be made in passing waits until the keys have
		# rested for a moment, see HeldKeys.
		var waits := _is_naming(main) or main.dialogue._entry.visible or main.dialogue._options.get_child_count() > 0
		var pause := ceili(HeldKeys.SETTLE_SECONDS * 60) + 6 if waits else 6
		await _frames(pause)
		frames += pause
	var start := (current_scene as Main).world.player.position
	for code in MOVES:
		Input.parse_input_event(_key_event(code, true))
		await _frames(WALK_FRAMES)
		Input.parse_input_event(_key_event(code, false))
		await _frames(1)
		if not _is_free() or (current_scene as Main).world.player.position != start:
			return
	_fault("the player cannot walk away from %s" % start)


func _is_free() -> bool:
	return (current_scene as Main).world.player.input_enabled


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_fault(label)


func _fault(label: String) -> void:
	if _told.has(label):
		return
	_told.append(label)
	faults += 1
	print("FAULT game %d, input %d: %s\n      after %s\n      with %s" % [_episode, _inputs, label, ", ".join(_last), _describe()])


func _describe() -> String:
	var main := current_scene as Main
	if main == null:
		return "the start menu"
	var shown := _was_shown.keys().filter(func(thing: String) -> bool: return _was_shown[thing])
	var party := main.session.party.map(func(creature: CreatureInstance) -> String:
		return "%s %d (%d HP)" % [creature.definition.id, creature.level, creature.current_hp])
	return "%s; party %s; at %s; facts %s; notice '%s'; talk '%s'; focus %s" % [
		shown, party, main.world.player.position.round(), main.session.world_state.encode(), main.notice.text,
		main.dialogue._message.text, root.gui_get_focus_owner(),
	]
