extends SceneTree
## A handheld with a screen of 1280 x 800, held in both hands: the smallest letters are
## tall enough to read, nothing is cut off, the game stands still without the focus, and
## what the player has set is there after a restart.

const FamiliarFeature := preload("res://src/world/features/familiar.gd")
const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIZE := Vector2i(1280, 800)
## Screen pixels. The small letters count, not only the capitals.
const LOWEST_LETTER := 9
## Letters without anything above or below, of which every text has some.
const LOW_LETTERS := "acemnorsuvwxz"
const FOCUS_OUT: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]
const FOCUS_IN: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_IN, Node.NOTIFICATION_APPLICATION_FOCUS_IN]

var failures := 0
var _main: Main
var _folder: DirAccess
## Screen -> height of its lowest letter, and of its lowest capital, in screen pixels.
var _measured: Dictionary[String, Vector2] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_test_handheld")
	root.size = SIZE
	_test_screen_settings()
	await _test_menu_keeps_settings()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _settle()
	await _test_letters()
	await _test_focus()
	_main.free()
	_expect(not paused, "a game that is left leaves nothing standing still")
	for screen in _measured:
		print("%-24s lowest letter %4.1f, lowest capital %4.1f" % [screen, _measured[screen].x, _measured[screen].y])
	print("handheld: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Letters ---


func _test_letters() -> void:
	_measure("world")
	_main.notice.text = "A word at the top."
	await _settle()
	_measure("notice")
	_main.dialogue.say("Doctor", ["Hello."])
	await _settle()
	_measure("talk")
	_main.dialogue._answered.emit(-1)
	_main.dialogue.ask("What will you call it?", "Wick")
	await _settle()
	_measure("naming a creature")
	_main.dialogue._answered.emit(-1)
	var naming := NamingBox.new()
	_main.dialogue.get_parent().add_child(naming)
	naming.ask("What will you call it?", "Wick", FamiliarFeature.PORTRAIT)
	_main.world.set_player_input_enabled(false)
	await _settle()
	_expect(not _main.prompt.is_visible_in_tree(), "beside a box the buttons of the world are not named")
	_measure("naming the familiar")
	naming.free()
	_main.world.set_player_input_enabled(true)

	_main._open_inventory()
	for category in InventoryScreen.CATEGORIES:
		_main.inventory._on_category_pressed(category)
		await _settle()
		_measure("satchel")
	_main._close_inventory()
	_main.journal.open()
	for page in _main.journal.page_count():
		_main.journal.turn_to(page)
		await _settle()
		_measure("journal")
	var footer: Control = _main.journal._footer
	_expect(SIZE.y - footer.get_global_rect().end.y < 24, "the journal fills the screen: %s" % footer.get_global_rect())
	_main.journal.hide()
	_main._update_player_input()
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 7))
	_main.party_screen.open_party()
	await _settle()
	_measure("party")
	for mode: PartyScreen.Mode in [PartyScreen.Mode.MOVES, PartyScreen.Mode.OUTFIT]:
		_main.party_screen._select(0)
		_main.party_screen._show_mode(mode)
		await _settle()
		_measure("moves and outfit")
	_main.party_screen.open_sanctuary()
	await _settle()
	_measure("sanctuary")
	_main._close_party()
	_main.pause.open()
	await _settle()
	_measure("pause")
	_main.pause._list._open_sound()
	await _settle()
	_measure("sound")
	_main.pause._list._close_sound()
	_main.pause._resume()
	_main.world.place_player(Vector2(1662, 850))
	_main.world.get_node("Pool")._show_hint("It dives. Too close, too fast.", 3.0)
	await _settle()
	_measure("words in the world")

	var foe := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)
	foe.status = &"scorched"
	_main.world.battle([foe] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _until_choice()
	_measure("battle")
	_main.battle._open_techniques()
	await _settle()
	_measure("battle, techniques")
	_main.battle._open_party()
	await _settle()
	_measure("battle, party")
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0:
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame
	await _settle()
	_expect(_main.progress.visible, "the summary shows")
	_measure("after a battle")
	while _main.progress.visible or _main.dialogue.visible:
		await _pad(JOY_BUTTON_A)


## All words that show now: how tall their letters are, and that they are on the screen.
func _measure(screen: String) -> void:
	var found := 0
	for control: Control in root.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control is LineEdit) or control.text.is_empty():
			continue
		if control is Button and control.get_child_count() > 0 and _main != null and _main.battle.is_ancestor_of(control):
			continue  # Its words are labels.
		found += 1
		var settings: LabelSettings = control.label_settings if control is Label else null
		var font: FontFile = settings.font if settings != null else control.get_theme_font("font")
		var size: int = settings.font_size if settings != null else control.get_theme_font_size("font_size")
		var drawn: float = (root.get_final_transform() * control.get_global_transform_with_canvas()).get_scale().y * size / font.fixed_size
		var height := Vector2(_height(font, LOW_LETTERS), _height(font, "H")) * drawn
		var before: Vector2 = _measured.get(screen, Vector2.INF)
		_measured[screen] = before.min(height)
		_expect(height.x >= LOWEST_LETTER, "%s: '%s' has letters of %.1f pixels" % [screen, control.text, height.x])
		var parent := control.get_parent()
		while parent != null and not parent is ScrollContainer:
			parent = parent.get_parent()
		if parent == null:
			# The words of the world move with its camera.
			var place := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
			_expect(root.get_visible_rect().encloses(place), "%s: '%s' is on the screen: %s" % [screen, control.text, place])
	_expect(found > 0, "%s has words" % screen)


## The lowest of these letters, in pixels of the font.
func _height(font: FontFile, letters: String) -> float:
	var result := INF
	for letter in letters:
		var glyph := font.get_glyph_index(font.fixed_size, letter.unicode_at(0), 0)
		result = minf(result, font.get_glyph_size(0, Vector2i(font.fixed_size, 0), glyph).y)
	return result


# --- The focus ---


func _test_focus() -> void:
	var player := _main.world.player
	_expect(player.input_enabled and not _main.pause.visible, "the player walks")
	for index in FOCUS_OUT.size():
		root.propagate_notification(FOCUS_OUT[index])
		await _settle()
		_expect(paused and _main.pause.visible, "without the focus the game pauses")
		# A gamepad is heard all the same, but this is meant for another program.
		await _pad(JOY_BUTTON_B)
		_expect(_main.pause.visible, "and the gamepad does nothing")
		root.propagate_notification(FOCUS_IN[index])
		await _settle()
		_expect(not paused and _main.pause.visible, "with it the player is in the pause menu")
		await _pad(JOY_BUTTON_B)
		_expect(not _main.pause.visible and player.input_enabled, "and goes on from there")

	# A talk or a battle has nothing to open, but stands still as well.
	_main.dialogue.say("Doctor", ["Hello."])
	await _settle()
	root.propagate_notification(FOCUS_OUT[0])
	await _pad(JOY_BUTTON_A)
	_expect(_main.dialogue.visible and not _main.pause.visible, "a talk waits")
	root.propagate_notification(FOCUS_IN[0])
	await _pad(JOY_BUTTON_A)
	_expect(not _main.dialogue.visible, "and goes on")

	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 1)] as Array[CreatureInstance], BattleState.Kind.WILD)
	await process_frame
	root.propagate_notification(FOCUS_OUT[0])
	var line := _main.battle._label_of(_main.battle._message).text
	for frame in 60:
		await process_frame
	_expect(_main.battle.menu.get_child_count() == 0 and _main.battle._label_of(_main.battle._message).text == line, "a battle waits")
	root.propagate_notification(FOCUS_IN[0])
	await _until_choice()
	_main.battle._chosen.emit(BattleAction.withdraw())
	while _main.battle.visible:
		await process_frame
	await _settle()

	# Some systems do not say that the focus is back. A touch shows it.
	root.propagate_notification(FOCUS_OUT[0])
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(640, 20)
	touch.pressed = true
	Input.parse_input_event(touch)
	await _settle()
	_expect(not paused, "a touch goes on as well")
	touch = touch.duplicate()
	touch.pressed = false
	Input.parse_input_event(touch)
	await _settle()


# --- Settings ---


func _test_screen_settings() -> void:
	var window := Vector2i(1280, 720)
	var path := _folder.get_current_dir().path_join("screen.json")
	for screen: Array in [
		[Vector2i(1280, 800), true], [Vector2i(1280, 720), true], [Vector2i(1366, 768), true],
		[Vector2i(1920, 1080), false], [Vector2i(2560, 1440), false],
	]:
		var fresh := ScreenSettings.new()
		fresh.path = path
		fresh.read(screen[0], window)
		_expect(fresh.full_screen == screen[1], "the first start on %s" % screen[0])
	for wanted: bool in [true, false]:
		var chosen := ScreenSettings.new()
		chosen.path = path
		chosen.full_screen = wanted
		chosen.write()
		for screen: Vector2i in [SIZE, Vector2i(1920, 1080)]:
			var later := ScreenSettings.new()
			later.path = path
			later.read(screen, window)
			_expect(later.full_screen == wanted, "the choice of the player holds")
	FileAccess.open(path, FileAccess.WRITE).store_string("{")
	var damaged := ScreenSettings.new()
	damaged.path = path
	damaged.read(Vector2i(1920, 1080), window)
	_expect(not damaged.full_screen, "a damaged file is like none")
	DirAccess.remove_absolute(path)


## Chosen in the menu with the gamepad, and read again as the next start does.
func _test_menu_keeps_settings() -> void:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(_folder.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	await _settle()
	_measure("start menu")
	var screen := PixelView.screen_settings
	screen.path = _folder.get_current_dir().path_join("screen.json")
	var sound := Sound.current_settings()
	sound.path = _folder.get_current_dir().path_join("sound.json")

	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	_expect(sound.step(SoundSettings.SOUNDS) == 0, "the gamepad turns the sounds")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_expect(screen.full_screen, "and chooses the full screen")
	var sound_later := SoundSettings.new()
	sound_later.path = sound.path
	sound_later.read()
	_expect(sound_later.step(SoundSettings.SOUNDS) == 0 and sound_later.step(SoundSettings.MUSIC) == SoundSettings.LOUDEST, "the sound is kept")
	var screen_later := ScreenSettings.new()
	screen_later.path = screen.path
	screen_later.read(Vector2i(1920, 1080), Vector2i(1280, 720))
	_expect(screen_later.full_screen, "the full screen is kept")

	screen.path = ""
	sound.path = ""
	sound.turn(SoundSettings.SOUNDS)
	PixelView.show_full_screen(root, false)
	menu.free()
	root.size = SIZE
	await _settle()


# --- Helpers ---


func _until_choice() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await _settle()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
