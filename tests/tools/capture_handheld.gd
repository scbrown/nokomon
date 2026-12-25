extends SceneTree
## Saves pictures at 1280 x 800 that a play-through does not take, into an existing
## folder: the prompts for every kind of gamepad, the summary for a
## full party, and a game that lost the focus.
##
##     godot --path . --script res://tests/tools/capture_handheld.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZE := Vector2i(1280, 800)

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	root.size = SIZE
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	Prompts.use_device(Prompts.Device.GAMEPAD, self)
	for printed: Prompts.Gamepad in Prompts.Gamepad.values():
		Prompts.gamepad_used = printed
		call_group(Prompts.GROUP, &"refresh_prompts")
		var kind: String = Prompts.Gamepad.keys()[printed].to_lower()
		await _save("world-" + kind)
		_main._open_inventory()
		await _save("satchel-" + kind)
		_main._close_inventory()
		_main.world.set_player_input_enabled(false)
		var naming := NamingBox.new()
		_main.dialogue.get_parent().add_child(naming)
		naming.ask("What will you call it?", "Wick", _main.session.familiar.portrait())
		await _save("naming-" + kind)
		naming.free()
		_main.world.set_player_input_enabled(true)
	Prompts.gamepad_used = Prompts.Gamepad.LETTERS
	_main.pause.open()
	_main.pause._list._open_sound()
	await _save("sound")
	_main.pause._list._close_sound()
	_main.pause._resume()

	var gains: Array[ProgressGain] = []
	for id: StringName in [&"mossling", &"ampust", &"brackenewt", &"cindervole", &"srmimilghel", &"gloamoth"]:
		var gain := ProgressGain.new()
		gain.creature = CreatureInstance.new(ContentCatalog.creature(id), 7)
		gain.steps.assign([ProgressGain.Step.new(6, 1670, 1600, 1670), ProgressGain.Step.new(7, 1920, 0, 440)])
		gain.experience = 510
		gain.hp = 2
		if id == &"mossling":
			gain.new_moves.assign([&"ivy_snare", &"moss_poultice"])
		gains.append(gain)
	_main.progress.show()
	_main.progress._show_summary(gains, "AFTER THE BATTLE")
	_main.progress._advance()
	await _save("after-the-battle")
	_main.progress._clear_page()
	_main.progress.hide()

	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _save("without-the-focus")
	_main.free()
	quit()


func _save(name: String) -> void:
	for frame in 12:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(name + ".png"))
