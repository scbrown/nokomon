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
	await process_frame
	var battle = main.get_node("Interface/BattleScreen")
	for species: String in ["Cindervole", "Gloamoth"]:
		var opponents: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(StringName(species.to_lower())), 4)]
		main.world.battle(opponents, BattleState.Kind.WILD)
		while battle.menu.get_child_count() == 0:
			await process_frame
		var definition = battle.state.active(1).definition
		_expect(definition.id == StringName(species.to_lower()), "authored stable ID")
		_expect(definition.affinity == (&"Fire" if species == "Cindervole" else &"Ghost"), "authored affinity")
		var idle = definition.battle_idle
		_expect(idle != null and idle.get_frame_count(&"idle") == 2, "two authored frames")
		_expect(idle.get_animation_loop(&"idle"), "idle loops")
		var portrait = battle.actors[1].portrait
		battle.actors[1].stand(opponents[0])
		# As in the world. How it stands in a battle is in test_battle_motion.gd.
		portrait.display(definition)
		portrait.set_process(false)
		var first = portrait.texture
		_expect(first == definition.battle_texture, "overworld and battle share resting pose")
		_expect(first.get_size() == Vector2(32, 32), "consistent native pixel density")
		_expect(portrait.size == Vector2(64, 64), "4x, half of it from the view")
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture != first, "idle advances")
		_expect(portrait.texture.get_image().get_data() != first.get_image().get_data(), "poses visibly differ")
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture == first, "idle returns to rest")
		battle.hide()
		portrait._process(0.5 / portrait.pace)
		_expect(portrait.texture == first, "hidden encounter pauses")
		battle.show()
		battle.actors[1].stand(opponents[0])
		# As in the world. How it stands in a battle is in test_battle_motion.gd.
		portrait.display(definition)
		portrait.set_process(false)
		_expect(portrait.texture == first, "encounter resets pose")
		if "--screenshots" in OS.get_cmdline_user_args():
			for frame in range(2):
				if frame == 1:
					portrait._process(0.5 / portrait.pace)
				await process_frame
				await RenderingServer.frame_post_draw
				var path := "res://design/screenshots/%s-battle-%d.png" % [definition.id, frame]
				_expect(root.get_texture().get_image().save_png(path) == OK, "screenshot saved")
	main.free()
	if failures == 0:
		print("Pixel creature tests passed.")
	quit(failures)


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
