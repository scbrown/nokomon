extends SceneTree

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle := BattleScreen.new()
	root.add_child(battle)
	battle.start_battle("Mossling", "curious")
	var definition := battle.enemy_creature.definition
	_expect(definition.id == &"mossling", "encounter uses authored definition")
	_expect(definition.battle_idle.get_frame_count(&"idle") == 2, "two idle frames")
	var portrait := battle.enemy_texture
	portrait.set_process(false)
	var first := portrait.texture
	_expect(first.get_size() == Vector2(32, 32), "native frame resolution")
	portrait._process(0.5)
	_expect(portrait.texture != first, "idle advances after half a second")
	portrait._process(0.5)
	_expect(portrait.texture == first, "idle loops")
	battle.hide()
	portrait._process(0.5)
	_expect(portrait.texture == first, "hidden battles pause")
	battle.start_battle("Srmimilghel", "wary")
	_expect(not portrait.is_processing(), "static creature stops animation")
	_expect(portrait.texture == battle.SRMIMILGHEL.battle_texture, "static art preserved")
	battle.start_battle("Mossling", "curious")
	_expect(portrait.texture == first, "new encounter resets idle")
	_expect(portrait.size == Vector2(220, 145), "battle portrait retains arena scale")
	battle.free()
	if failures == 0:
		print("Creature portrait tests passed.")
	quit(failures)


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
