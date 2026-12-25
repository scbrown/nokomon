extends SceneTree
## Saves pictures of what the neighbors propose before a decision into an existing folder:
## the porter speaking for the town, the journal with what was heard under the open questions,
## also late with five decided, and the words that come back at the sluice.
##
##     godot --path . --script res://tests/tools/capture_proposals.gd -- <folder> 1280 720
##
## Main is not the current scene here, so no save is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	await _begin({})
	await _porter()
	_main.free()
	await _begin({})
	for who: StringName in [&"farmhand", &"orchardist", &"porter", &"milliner"]:
		Proposals.note_said(who, _main.session.world_state)
	await _journal("journal-water")
	await _sluice()
	_main.free()
	await _begin({WaterDecision.FACT: WaterDecision.POOL, &"guardian_calmed": true, &"doctor_met": true})
	for who: StringName in [&"farmer", &"orchardist", &"elder", &"porter", &"doctor"]:
		Proposals.note_said(who, _main.session.world_state)
	await _journal("journal-path-and-caps")
	_main.free()
	# Late: five are decided while the caps are still open.
	await _begin({
		&"pool_snags_cleared": 3, &"guardian_calmed": true, &"nurse_log": "broken", &"doctor_met": true,
		WaterDecision.FACT: WaterDecision.TOWN, PathDecision.FACT: PathDecision.THROUGH,
	})
	for who: StringName in [&"farmer", &"orchardist", &"porter", &"doctor"]:
		Proposals.note_said(who, _main.session.world_state)
	await _journal("journal-five-and-caps")
	_main.free()
	quit()


## Without being asked: the porter says it the first time the player speaks to them.
func _porter() -> void:
	_main.world._camera.position_smoothing_enabled = false
	_send_wild_away()
	var town := _main.world.get_node("TownWater")
	_main.world.place_player(town.place_of(&"porter") + Vector2(0, 30))
	await create_timer(0.5).timeout
	town.interact(_main.world.player.position)
	await create_timer(0.3).timeout
	await _save("porter-proposes")


func _sluice() -> void:
	_main.journal.hide()
	_main.session.world_state.set_fact(&"guardian_calmed", true)
	_main.world._camera.position_smoothing_enabled = false
	_send_wild_away()
	var sluice := _main.world.get_node("Sluice")
	_main.world.place_player(sluice.FEET + Vector2(-60, 30))
	await create_timer(0.5).timeout
	sluice._decide()
	for press in 12:
		if _main.dialogue._message.text.begins_with("You remember"):
			break
		await _press(KEY_F)
	await create_timer(0.3).timeout
	await _save("sluice-remembered")


func _journal(picture_name: String) -> void:
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	await process_frame
	_main.journal.turn_to(_main.journal._decisions_page())
	await create_timer(0.3).timeout
	await _save(picture_name)


func _begin(facts: Dictionary) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(Millinery.MET, true)
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	root.add_child(_main)
	await process_frame


func _send_wild_away() -> void:
	for creature in _main.world._creatures:
		creature.leave(1000.0)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _save(picture_name: String) -> void:
	await DrawSeldom.save(self, _folder.path_join(picture_name + ".png"))
