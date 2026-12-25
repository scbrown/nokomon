extends SceneTree
## Pictures of battles at the reader's pace and of food from the hand, in the running
## game with a temporary save. The second argument picks a part, `wild`, `guardian`,
## `moves` or `hand`. The frames of `hand` are for a recording at 15 pictures a second.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_reader_pace.gd -- <folder> <part>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const CLEARING := Vector2(1180, 470)

var _folder: String
var _main: Main
var _screen: BattleScreen
var _is_recording := false
var _frame := 0


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_reader_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	match OS.get_cmdline_user_args()[1]:
		"wild":
			await _wild_battle()
		"guardian":
			await _guardian()
		"moves":
			await _new_moves()
		"hand":
			# One window pixel for each pixel of the game, or a recording takes many minutes.
			root.size = Vector2i(640, 360)
			await _befriend_by_hand()
	temporary = null
	quit()


func _wild_battle() -> void:
	_begin([_creature(&"brackenewt", 9), _creature(&"mossling", 9)], [_creature(&"cindervole", 5)], BattleState.Kind.WILD)
	await _wait(1.0)
	await _save("1-first-battle")
	await _until_menu()
	_screen.menu.get_node("Offer Food").pressed.emit()
	while not _screen._sign.text.contains("GO ON"):
		await process_frame
	await _wait(1.0)
	await _save("3-refusal")
	await _key(KEY_F)
	await _until_menu()
	_screen._open_party()
	await process_frame
	await _save("4-switch")
	_screen._go_back.call()
	_screen.menu.get_node("Techniques").pressed.emit()
	await process_frame
	await _key(KEY_F)
	while not _screen._label_of(_screen._message).text.contains(" HP"):
		await process_frame
	await _wait(0.3)
	await _save("2-one-line")


func _guardian() -> void:
	_main.world.place_player(Vector2(2355, 516))
	var guardian := _creature(&"antlermoth", 13)
	guardian.current_hp = int(guardian.max_hp() * 0.45)
	_begin([_creature(&"brackenewt", 9), _creature(&"mossling", 9)], [guardian], BattleState.Kind.GUARDIAN)
	await _until_menu()
	await _save("5-guardian-holds-still")
	_screen.menu.get_node("Techniques").grab_focus()
	await _save("6-guardian-techniques")


func _new_moves() -> void:
	var party: Array[CreatureInstance] = []
	for creature in ContentCatalog.creatures().slice(0, 6):
		party.append(CreatureInstance.new(creature, 5))
	_main.session.party.assign(party)
	var beaten: Array[CreatureInstance] = [_creature(&"antlermoth", 13)]
	_main.progress.after_battle(party, beaten, BattleState.Kind.GUARDIAN)
	_main.progress._advance()
	await _wait(0.2)
	await _save("7-new-moves")


func _befriend_by_hand() -> void:
	_main.world.place_player(CLEARING)
	process_frame.connect(_record)
	_is_recording = true
	var moss := _main.world.creature_named("Mossling")
	while not (moss.waits_for_player() and moss.is_in_reach()):
		await process_frame
	await _wait(0.8)
	await _key(KEY_F)
	await _wait(2.4)
	await _save("8-offer")
	await _key(KEY_F)
	await _wait(0.75)
	await _save("9-eating")
	while not _main.dialogue.visible:
		await process_frame
	await _wait(2.2)
	await _key(KEY_F)
	await _wait(1.8)
	await _key(KEY_F)
	await _wait(1.2)
	for letter in "Fern":
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter.unicode_at(0))
		await _wait(0.12)
	await _wait(0.6)
	await _key(KEY_ENTER)
	await _wait(1.6)
	while _main.progress.visible:
		await _key(KEY_F)
		await _wait(0.6)
	await _wait(1.6)
	await _save("10-joined")
	_is_recording = false


## Every fourth frame of 60 a second.
func _record() -> void:
	if not _is_recording:
		return
	_frame += 1
	if _frame % 4 == 0:
		root.get_texture().get_image().save_png(_folder.path_join("frame-%04d.png" % (_frame / 4)))


func _begin(party: Array[CreatureInstance], opponents: Array[CreatureInstance], kind: BattleState.Kind) -> void:
	_main.session.party.assign(party)
	_main.world.battle(opponents, kind)


func _creature(id: StringName, level: int) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level)


func _until_menu() -> void:
	while _screen.menu.get_child_count() == 0 or _screen._settling > 0.0:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _key(code: Key, letter := 0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _save(picture: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
