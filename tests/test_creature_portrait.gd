extends SceneTree

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var actor := BattleActor.new(BattleState.OPPONENT, Vector2(400, 200))
	root.add_child(actor)
	# As a new creature is at first, without a stance that is drawn for a battle.
	var definition: CreatureDefinition = ContentCatalog.creature(&"gloamoth").duplicate()
	definition.battle_motion = null
	actor.stand(CreatureInstance.new(definition, 4))
	_expect(definition.battle_idle.get_frame_count(&"idle") == 2, "two idle frames")
	var portrait := actor.portrait
	portrait.set_process(false)
	# Its temper has a pace of its own, see test_tempers.gd.
	portrait.pace = 1.0
	var first := portrait.texture
	_expect(first.get_size() == Vector2(32, 32), "native frame resolution")
	portrait._process(0.5)
	_expect(portrait.texture != first, "idle advances after half a second")
	portrait._process(0.5)
	_expect(portrait.texture == first, "idle loops")
	actor.hide()
	portrait._process(0.5)
	_expect(portrait.texture == first, "hidden battles pause")
	actor.stand(CreatureInstance.new(ContentCatalog.creature(&"srmimilghel"), 4))
	_expect(portrait.is_processing(), "in a battle the hand-drawn ones move")
	portrait.display(ContentCatalog.creature(&"srmimilghel"))
	actor._measure()
	_expect(not portrait.is_processing(), "static creature stops animation")
	_expect(portrait.texture == ContentCatalog.creature(&"srmimilghel").battle_texture, "static art preserved")
	_expect(portrait.size == Vector2(120, 120), "a finer grain at 2x: %s" % portrait.size)
	_expect(actor.reach.y == 81, "and its feet on the ground")
	actor.stand(CreatureInstance.new(definition, 4))
	_expect(portrait.texture == first, "new encounter resets idle")
	_expect(portrait.size == Vector2(64, 64), "pixel art at 4x, half of it from the view")
	actor.free()
	if failures == 0:
		print("Creature portrait tests passed.")
	quit(failures)


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
