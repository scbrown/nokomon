extends SceneTree
## The credits page of the start menu shows NOTICES.txt and every licence of the work of
## others, and leads back to the settings with keys and by touch.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const NOTICES := "res://NOTICES.txt"

var failures := 0
var _path: String
var _menu: StartMenu


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_credits_test")
	_path = folder.get_current_dir().path_join("save.json")
	_test_notices()
	await _test_page()
	Sound.fall_silent()
	folder = null
	print("credits: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _test_notices() -> void:
	var notices := FileAccess.get_file_as_string(NOTICES)
	for wanted: String in ["Godot Engine 4.7.1", "MIT License", "Andrea Calabró", "CC BY 4.0", "Galmuri", "Lee Minseo", "SIL Open Font License 1.1"]:
		_expect(wanted in notices, "the notices name: " + wanted)
	_expect(Engine.get_version_info().string.begins_with("4.7.1"), "the notices name the Godot that runs the game")


func _test_page() -> void:
	_menu = load("res://src/ui/start/start_menu.tscn").instantiate()
	_menu.store = SaveStore.new(_path)
	change_scene_to_node(_menu)
	await _settle()
	await _choose(StartMenu.SETTINGS)
	_expect(_menu._list.has_option(StartMenu.CREDITS), "the credits are in the settings")
	await _choose(StartMenu.CREDITS)
	var page := _menu._credits
	_expect(page.is_open() and page.is_visible_in_tree(), "Credits opens the page")
	_expect(not _menu._list.is_visible_in_tree(), "and the menu makes room for it")
	var shown := page.shown_text()
	var notices := FileAccess.get_file_as_string(NOTICES).strip_edges()
	_expect(shown.begins_with(notices), "the page shows the whole of NOTICES.txt first")
	for line: String in notices.split("\n", false):
		_expect(line.strip_edges() in shown, "it lists: " + line.strip_edges())
	_expect(Engine.get_license_text().strip_edges() in shown, "the licence of Godot")
	_expect(FileAccess.get_file_as_string(CreditsPage.LETTERS).strip_edges() in shown, "the licence of the letters")
	for licence: String in Engine.get_license_info():
		_expect(("Licence: " + licence) in shown, "and the licence " + licence)
	_expect(shown == CreditsPage.text(), "the same words as the licences beside the public page")

	var scroll: ScrollContainer = page._scroll
	await _key(KEY_S)
	await _key(KEY_DOWN)
	_expect(scroll.scroll_vertical > 0, "down scrolls the text")
	_expect(page.is_open(), "and leaves the page open")
	await _key(KEY_ESCAPE)
	_expect(not page.is_open() and _menu._list.is_visible_in_tree(), "Escape closes it")
	_expect(_menu._list.selected_option() == StartMenu.CREDITS, "back on the settings, at Credits")

	await _key(KEY_F)
	_expect(page.is_open() and scroll.scroll_vertical == 0, "it opens again at the top")
	await _touch(page._back)
	_expect(not page.is_open() and _menu._list.selected_option() == StartMenu.CREDITS, "Back is touched, and closes it")


func _choose(id: StringName) -> void:
	for step in 8:
		if _menu._list.selected_option() == id:
			await _key(KEY_F)
			return
		await _key(KEY_S)
	_expect(false, "%s cannot be reached" % id)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _touch(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * control.get_global_rect().get_center()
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
