extends "res://tests/test_story_player.gd"
## The story player on an upright phone with nothing but touches, as far as the first battle
## won, the clinic and the sanctuary behind it.


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(390, 800)
	var others := {}
	var note := func(event: InputEvent) -> void:
		# The engine makes a mouse of the first finger by itself.
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			others[event.get_class()] = true
	root.window_input.connect(note)
	var player := await _play({"part": "story", "until": "clinic_room", "touch": true})
	for step: String in ["menu", "familiar", "town_before", "mossling", "name_friend", "dress", "satchel", "keys", "journal", "two_fit", "heal", "clinic_room"]:
		_expect(player.result_of(step) == "done", "%s is done with fingers: %s" % [step, _last(player, step)])
	_expect(player.battles.any(func(battle: Dictionary) -> bool: return battle.result == "won"), "a battle is won: %s" % [player.battles])
	_expect(others.is_empty(), "nothing but fingers: %s" % [others.keys()])
	_end(player)
	print("Story with fingers finished with %d failure(s)." % failures)
	quit(1 if failures > 0 else 0)
