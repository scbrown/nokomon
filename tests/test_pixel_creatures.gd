extends SceneTree

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var battle = main.get_node("Interface/BattleScreen")
	for species: String in ["Cindervole", "Gloamoth"]:
		battle.start_battle(species, "wary" if species == "Cindervole" else "aggressive")
		var definition = battle.enemy_creature.definition
		_expect(definition.id == StringName(species.to_lower()), "authored stable ID")
		_expect(definition.affinity == (&"Fire" if species == "Cindervole" else &"Ghost"), "authored affinity")
		var idle = definition.battle_idle
		_expect(idle != null and idle.get_frame_count(&"idle") == 2, "two authored frames")
		_expect(idle.get_animation_loop(&"idle"), "idle loops")
		var portrait = battle.enemy_texture
		portrait.set_process(false)
		var first = portrait.texture
		_expect(first == definition.battle_texture, "overworld and battle share resting pose")
		_expect(first.get_size() == Vector2(32, 32), "consistent native pixel density")
		_expect(portrait.size == Vector2(220, 145), "fits existing enemy arena")
		portrait._process(0.5)
		_expect(portrait.texture != first, "idle advances")
		_expect(portrait.texture.get_image().get_data() != first.get_image().get_data(), "poses visibly differ")
		portrait._process(0.5)
		_expect(portrait.texture == first, "idle returns to rest")
		battle.hide()
		portrait._process(0.5)
		_expect(portrait.texture == first, "hidden encounter pauses")
		battle.start_battle(species, "wary")
		portrait.set_process(false)
		_expect(portrait.texture == first, "encounter resets pose")
		if "--screenshots" in OS.get_cmdline_user_args():
			for frame in range(2):
				if frame == 1:
					portrait._process(0.5)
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
