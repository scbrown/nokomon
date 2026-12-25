extends SceneTree
## Three people of Brassleaf wonder what the familiar is becoming: once when it has learned
## three things and once when it has learned everything, in the running game with a
## temporary save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_rules()
	_test_words()
	_folder = DirAccess.create_temp("nokomon_wondering_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_in_the_world()
	_folder = null
	print("wondering: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_rules() -> void:
	var facts := WorldState.new()
	var marks := Familiar.MARKS.values()
	for learned in marks.size() + 1:
		var expected := 0 if learned < 3 else 1 if learned < marks.size() else 2
		_expect(Wondering.stage_of(facts) == expected, "after %d things: %d" % [learned, Wondering.stage_of(facts)])
		_expect(Wondering.words_of(&"elder", facts).is_empty() == (expected == 0), "words after %d" % learned)
		if learned < marks.size():
			facts.set_fact(marks[learned], true)
	Wondering.note(&"elder", facts)
	_expect(Wondering.words_of(&"elder", facts).is_empty(), "said once")
	_expect(not Wondering.words_of(&"child", facts).is_empty(), "each for themselves")
	_expect(Wondering.words_of(&"porter", facts) == PackedStringArray(Wondering.WORDS[&"porter"][1]), "whoever comes late hears only the last of it")
	_expect(Wondering.words_of(&"doctor", facts).is_empty(), "nobody else")


## Nobody explains it, so nobody names a creature or a person.
func _test_words() -> void:
	var names: Array[String] = ["corin", "vale", "familiar", "wick"]
	for species in ContentCatalog.creatures():
		names.append(species.species_name.to_lower())
	for id in Wondering.WORDS:
		_expect(Wondering.WORDS[id].size() == 2, "%s speaks twice" % id)
		for stage: Array in Wondering.WORDS[id]:
			for line: String in stage:
				for one in names:
					_expect(not line.to_lower().contains(one), "%s names %s" % [id, one])


func _test_in_the_world() -> void:
	await _start()
	var facts := main.session.world_state
	var usual := {}
	for id in Wondering.WORDS:
		usual[id] = await _hear(id)
	for count: int in [3, Familiar.MARKS.size()]:
		for fact: StringName in Familiar.MARKS.values().slice(0, count):
			facts.set_fact(fact, true)
		for id in Wondering.WORDS:
			var expected: Array = Array(usual[id]) + Wondering.WORDS[id][0 if count == 3 else 1]
			var heard := await _hear(id)
			_expect(heard == expected, "%s after %d things: %s" % [id, count, heard])
			_expect(await _hear(id) == usual[id], "%s says it once" % id)
	main.free()
	await _start()
	_expect(await _hear(&"elder") == usual[&"elder"], "nor again after a restart")
	main.free()


## All that somebody says to whoever walks up to them.
func _hear(id: StringName) -> Array:
	var town := main.world.get_node("TownWater")
	var heard := []
	main.world.place_player(town.place_of(id) + Vector2(0, 36))
	main.world.player.face("up")
	await process_frame
	town.interact(town.place_of(id))
	while main.dialogue.visible and heard.size() < 12:
		heard.append(main.dialogue._message.text)
		await _press(KEY_F)
	return heard


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	# What the neighbors propose is heard already: test_proposals.gd has it.
	for who: StringName in Remembrance.NAMES:
		Proposals.note_said(who, main.session.world_state)
	root.add_child(main)
	await process_frame
	await process_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
