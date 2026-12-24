extends "res://tests/test_icehouse.gd"
## What the light of the familiar, the night and the rain change for the Frazel in the
## icehouse, how one gets out of the room, and a battle in which it shows every pose.


func _tests() -> void:
	await _light()
	await _night_and_rain()
	await _ways_out()
	await _marks()
	await _upright()
	await _battle()


# --- What the light, the night and the rain change ---


func _light() -> void:
	await _fresh()
	main.session.world_state.set_fact(&"adaptation_glow", true)
	_expect(main.session.familiar.glows(), "the familiar glows")
	await _stand(Vector2(160, 140))
	await _shut_door(true)
	await _until(func() -> bool: return icehouse._words.text == Feature.WORDS_LIGHT % "Wick", 15.0, "it stops at the edge of the light")
	await _physics(300)
	_expect(not main.dialogue.visible and stoat.behavior_rules.state == State.WATCH, "and comes no nearer")
	# Into the sawdust with the light.
	await _stand(Vector2(232, 146))
	await _press(KEY_F)
	_expect(main.dialogue.visible, "the sawdust is looked at")
	await _seconds(HeldKeys.SETTLE_SECONDS + 0.1)
	for key: Key in [KEY_S, KEY_F]:
		await _press(key)
	await _until(func() -> bool: return not icehouse._familiar.companion.visible, 5.0, "the familiar digs in")
	await _until(func() -> bool: return main.dialogue.visible, 25.0, "now it comes")
	await _finish_talk_and_name()
	_expect(icehouse._familiar.companion.visible, "the familiar is back")
	_expect(main.session.party.back().definition.id == &"frazel", "and Frazel comes along")


func _night_and_rain() -> void:
	await _fresh()
	main.session.clock.seconds = 600.0
	_expect(main.session.clock.is_night() and not main.session.clock.is_raining(), "a dry night")
	await _stand(Vector2(160, 150))
	_expect(not icehouse._room._day.visible, "no day comes in")
	await _until(func() -> bool: return main.dialogue.visible, 25.0, "at night the open door does not matter")
	await _fresh()
	main.session.clock.seconds = 450.0
	_expect(main.session.clock.is_raining() and not main.session.clock.is_night(), "rain by day")
	await _stand(Vector2(160, 176))
	await _until(func() -> bool: return icehouse._words.text == Feature.WORDS_DRAUGHT, 20.0, "in the rain it comes as far as the cool air reaches")
	_expect(not main.dialogue.visible, "but no farther")
	await _stand(Vector2(160, 130))
	await _until(func() -> bool: return main.dialogue.visible, 25.0, "and all the way to one who stands farther in")


## Whoever is moved away is not kept in the room, and nor is the familiar.
func _ways_out() -> void:
	await _fresh()
	main.session.world_state.set_fact(&"adaptation_glow", true)
	await _stand(Vector2(232, 146))
	icehouse._is_hidden = icehouse._familiar.send_to(icehouse, Room.at(Room.IN_HEAP), "idle_left")
	await _until(func() -> bool: return not icehouse._familiar.companion.visible, 5.0, "it digs in")
	main._wake_at_clinic("Nobody in your party could go on.")
	await _seconds(1.0)
	await _finish_talk()
	_expect(main.world.player.indoor_limits == main.world.get_node("Clinic").inside.limit_step, "the clinic has its own walls")
	_expect(icehouse._familiar.companion.visible and not icehouse._is_hidden, "and the familiar is there")
	_expect(ItemUse._point_to_spring(Room.at(Room.BY_WAY_IN)) == ItemUse._point_to_spring(Room.DOOR), "the compass points as it does at the door")
	_expect(StoryGuide.next_friend(main.session.world_state).id != &"frazel", "no hint names it")


# --- Battle ---


## It strikes, is hit, uses its Instinct and is spent.
## Whoever would answer the key has a mark, on the screen and near the player.
func _marks() -> void:
	root.size = Vector2i(1280, 720)
	await _fresh()
	var nobody := WorldFeature.NOBODY
	_expect(icehouse.mark_over(Feature.KEEPER - Vector2(40, 0)) == WorldArt.over_person(Feature.KEEPER), "over the keeper")
	_expect(icehouse.mark_over(Feature.DOOR) == Feature.FEET + Feature.DOOR_MARK, "over the way in")
	_expect(icehouse.mark_over(Vector2(690, 1080)) == nobody, "and nowhere else")
	for case: Array in [
		[Vector2(160, 126), &"ice"], [Vector2(232, 146), &"heap"], [Vector2(160, 184), &"door"], [Vector2(100, 150), &""],
	]:
		await _stand(case[0])
		var mark: Vector2 = icehouse.mark_over(main.world.player.position)
		_expect((mark == nobody) == case[1].is_empty(), "a mark where something answers: %s" % [case])
		if mark == nobody:
			continue
		_expect(mark == icehouse._room.mark_over(case[1]), "over the right thing: %s" % [case])
		_expect(root.get_visible_rect().has_point(root.canvas_transform * mark), "on the screen: %s, %s" % [case, root.canvas_transform * mark])
	await _stand(Vector2(160, 176))
	main.world.player.face("down")
	_expect(main.world.mark_place() == icehouse._room.mark_over(&"door") and main.world.try_interact() and icehouse._is_shut, "the door has the mark, and shuts")


## In a window that is higher than wide all the words stay on the screen.
func _upright() -> void:
	root.size = Vector2i(720, 1280)
	await _fresh()
	for place: Vector2 in [Vector2(84, 140), Vector2(230, 146)]:
		await _stand(place)
		await _physics(100)
		_expect(icehouse._words.visible, "there are words")
		var shown := root.canvas_transform * icehouse._words.get_global_rect()
		_expect(root.get_visible_rect().encloses(shown), "all of them can be read: %s" % shown)
	root.size = Vector2i(1280, 720)
	await _physics(4)


func _battle() -> void:
	await _fresh()
	var species := ContentCatalog.creature(&"frazel")
	var friend := CreatureInstance.new(species, 7, "Rime")
	main.session.party.assign([friend])
	main.world.battle([CreatureInstance.new(species, 6)], BattleState.Kind.WILD)
	var seen := {}
	var turn := 0
	for tick in 12000:
		await _physics(1)
		if not main.battle.visible:
			break
		for actor: BattleActor in main.battle.actors:
			seen[actor.portrait.pose] = true
		if main.battle._sign.text.contains("GO ON"):
			await _press(KEY_F)
		var choice := main.battle.menu.get_node_or_null("Instinct" if turn == 0 else "Techniques")
		if choice == null:
			choice = main.battle.menu.get_node_or_null("Ice Drift")
		if choice is Button and not choice.disabled:
			turn += 1
			choice.pressed.emit()
	_expect(turn > 2 and not main.battle.visible, "the battle goes on to its end, after %d choices" % turn)
	for pose: StringName in [&"windup", &"strike", &"hit", &"instinct", &"spent"]:
		_expect(seen.has(pose), "it is seen in the pose %s: %s" % [pose, seen.keys()])
