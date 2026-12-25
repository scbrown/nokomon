extends SceneTree

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var world = main.get_node("ExplorationWorld")
	world.set_player_input_enabled(false)
	var battle = main.get_node("Interface/BattleScreen")
	var found: VisibleCreature
	for creature: VisibleCreature in world._creatures:
		if creature.creature_name == "Brackenewt":
			found = creature
	_expect(found != null, "Fernwood contains Brackenewt")
	if found != null:
		_expect(found.behavior == "wary", "newt waits for an approach")
		# It is befriended at its pool, so it is met in battle only as a partner.
		var newt := CreatureInstance.new(ContentCatalog.creature(found.creature_id()), 4)
		world.battle([newt] as Array[CreatureInstance], BattleState.Kind.RIVAL)
		while battle.menu.get_child_count() == 0:
			await process_frame
		var definition = battle.state.active(1).definition
		_expect(definition.id == &"brackenewt", "the world creature names its species")
		_expect(definition.affinities() == [&"Water"], "sixth species adds Water")
		_expect(found.creature_texture == definition.battle_texture, "resting art shared with world")
		_expect(battle.visible, "the world opens the battle")
		var idle = definition.battle_idle
		_expect(idle.get_frame_count(&"idle") == 2, "two idle frames")
		_expect(idle.get_animation_loop(&"idle"), "idle loops")
		_expect(idle.get_animation_speed(&"idle") == 2.0, "half-second poses")
		var portrait = battle.actors[1].portrait
		# Its quiet frames, as in the world: for a battle it has a stance of its own.
		var quiet := CreatureInstance.new(definition.duplicate(), 4)
		quiet.definition.battle_motion = null
		battle.actors[1].stand(quiet)
		portrait.set_process(false)
		var first = portrait.texture
		_expect(first.get_size() == Vector2(32, 32), "32 px resting art")
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture.get_size() == Vector2(32, 32), "32 px breathing art")
		_expect(portrait.texture.get_image().get_data() != first.get_image().get_data(), "poses differ")
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture == first, "loop returns to resting pose")
		battle.hide()
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture == first, "hidden battle pauses")
		battle.show()
		battle.actors[1].stand(quiet)
		portrait.set_process(false)
		_expect(portrait.texture == first, "new battle resets idle")
		if "--screenshots" in OS.get_cmdline_user_args():
			for frame in range(2):
				if frame == 1:
					portrait._process(0.5 / portrait.pace)
				await process_frame
				await RenderingServer.frame_post_draw
				_expect(root.get_texture().get_image().save_png("res://design/screenshots/brackenewt-battle-%d.png" % frame) == OK, "battle screenshot saved")
	main.free()
	if failures == 0:
		print("Brackenewt tests passed.")
	quit(failures)


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
