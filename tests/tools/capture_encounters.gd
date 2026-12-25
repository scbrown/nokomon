extends SceneTree
## Pictures of the rival and the guardian in the running game, before, during and
## after their battles, played with keys and a temporary save.
##
##     godot --path . --script res://tests/tools/capture_encounters.gd -- <folder> [rival] [guardian]

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	root.size = Vector2i(1280, 720)
	Engine.time_scale = 4.0
	var temporary := DirAccess.create_temp("nokomon_encounter_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	# No opening scene, and light enough to walk into the Hollow.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false

	var parts := DrawSeldom.words().slice(1)
	if parts.is_empty() or "rival" in parts:
		await _rival()
	if parts.is_empty() or "guardian" in parts:
		await _guardian()
	temporary = null
	quit()


func _rival() -> void:
	_main.world.place_player(Vector2(951, 501))
	await _press(KEY_F)
	await _save("rival-1-not-ready")
	await _finish_talking()
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 7))
	_make_strong()
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("rival-2-reason")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("rival-3-question")
	await _battle("rival-4-battle")
	await _save("rival-5-won")
	await _finish_talking()
	await _save("rival-6-aside")


func _guardian() -> void:
	_make_strong()
	_main.world.place_player(Vector2(2355, 516))
	await _save("guardian-1-on-watch")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("guardian-2-reason")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("guardian-3-warning")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("guardian-4-question")
	await _battle("guardian-5-battle")
	await _press(KEY_F)
	await _save("guardian-6-calmed")
	await _finish_talking()
	_main.world.place_player(Vector2(2436, 414))
	await _save("guardian-7-aside")


func _make_strong() -> void:
	for index in _main.session.party.size():
		_main.session.party[index] = CreatureInstance.new(_main.session.party[index].definition, 40)


## Accept the battle, win it and go on to the first line after it.
func _battle(picture: String) -> void:
	await _press(KEY_S)
	await _press(KEY_F)
	# Until both are in and it is the player's turn.
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await _save(picture)
	while _main.battle.visible or _main.progress.visible or not _main.dialogue.visible:
		await _press(KEY_ENTER)


func _finish_talking() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)
	# Whoever steps aside takes a moment.
	await create_timer(2.0).timeout


func _save(picture: String) -> void:
	for frame in 4:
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
