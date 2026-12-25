extends SceneTree
## Saves pictures of what the game says to a party that is not ready: the hints, Corin
## and the familiar before Antlermoth, and of Corin's fourth creature.
##
##     xvfb-run godot --path . --resolution 1280x720 --script res://tests/tools/capture_readiness.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const TOWN := Vector2(820, 640)
const CORIN := Vector2(964, 501)
const HOLLOW := Vector2(2340, 513)
const MOST_PRESSES := 60

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	var saves := DirAccess.create_temp("nokomon_readiness_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(saves.get_current_dir().path_join("save.json"))
	for fact: StringName in [&"brackenewt_joined", &"adaptation_glow"]:
		_main.session.world_state.set_fact(fact, true)
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	await process_frame

	_set_party([&"ampust", &"mossling"], 5)
	await _hint("1-hint-friends")
	_set_party([&"ampust", &"mossling", &"brackenewt", &"cindervole", &"srmimilghel"], 4)
	await _hint("2-hint-practice")
	_set_party([&"ampust", &"mossling", &"brackenewt", &"cindervole", &"srmimilghel"], 9, 0.2)
	await _hint("3-hint-rest")

	await _hear(CORIN, "see the doctor", "4-corin-tired")
	_set_party([&"mossling", &"brackenewt"], 3)
	await _hear(CORIN, "In your place", "5-corin-would-wait")
	_set_party([&"mossling", &"brackenewt"], 6)
	await _hear(CORIN, "as strong as these", "9-corin-how-many")
	_set_party([&"ampust", &"mossling", &"brackenewt", &"cindervole", &"srmimilghel", &"gloamoth"], 4)
	await _hear(CORIN, "Plumb", "6-corin-against-six")
	await _hear(CORIN, "four creatures", "7-corin-still-asks")
	_main.session.world_state.set_fact(&"rival_beaten", true)
	await _hear(HOLLOW, "leans against", "8-familiar-would-wait")
	quit()


func _set_party(species: Array[StringName], level: int, hp := 1.0) -> void:
	_main.session.party.clear()
	for id in species:
		var creature := CreatureInstance.new(ContentCatalog.creature(id), level)
		creature.current_hp = ceili(creature.max_hp() * hp)
		_main.session.party.append(creature)


func _hint(picture: String) -> void:
	if not DrawSeldom.wants(picture):
		return
	_main.world.place_player(TOWN)
	# The line shows each hint for a while before the next one.
	var line := StoryGuide.line(_main.session.party, _main.session.world_state)
	while _main.notice.text != line:
		await process_frame
	await create_timer(0.5).timeout
	await _save(picture)


## Talk to whoever is there until these words come, and leave without a battle.
func _hear(place: Vector2, words: String, picture: String) -> void:
	if not DrawSeldom.wants(picture):
		return
	_main.world.place_player(place)
	for tick in 4:
		await physics_frame
	await _press(KEY_F)
	for press in MOST_PRESSES:
		if not _main.dialogue.visible and _main.world.player.input_enabled:
			break
		if _main.dialogue.visible and _main.dialogue._message.text.contains(words):
			await create_timer(1.5).timeout
			await _save(picture)
			words = "nothing more"
		await _press(KEY_ENTER)
		await create_timer(0.1).timeout


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
