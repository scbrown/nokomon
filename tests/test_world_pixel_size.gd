extends SceneTree
## Everything that stands in the world is drawn at one pixel size, on its feet.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var world: ExplorationWorld = load("res://src/world/exploration_world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var sprite: AnimatedSprite2D = world.player.get_node("Sprite")
	_expect(sprite.scale == Vector2.ONE * ExplorationWorld.PIXEL, "the player is drawn at the world's pixel size")
	for species: String in ["Mossling", "Cindervole", "Gloamoth", "Brackenewt", "Srmimilghel"]:
		var creature := world.creature_named(species)
		var rect := creature.texture_rect()
		var texture := creature.creature_texture
		var scale := rect.size.y / texture.get_height()
		_expect(rect.size == texture.get_size() * scale and scale == roundf(scale), "%s keeps whole pixels" % species)
		_expect(scale == (1.0 if species == "Srmimilghel" else 3.0), "%s has the right scale" % species)
		var feet := rect.position.y + texture.get_image().get_used_rect().end.y * scale
		_expect(is_equal_approx(feet, VisibleCreature.GROUND), "%s stands on its shadow" % species)
	var large := VisibleCreature.new()
	large.creature_texture = load("res://assets/gen/kilnvole_idle_0.png")
	_expect(large.texture_rect().size == Vector2(144, 144), "a grown creature is larger, not finer")
	large.free()
	_expect(world.y_sort_enabled, "whoever stands further down is in front")
	for child in world.get_children():
		if child is Sprite2D:
			_expect(child.z_index == 0, "scenery at %s takes part in that order" % child.position)
		if child is Polygon2D:
			_expect(child.z_index < 0, "shadows lie under the scenery")
	world.free()
	if failures == 0:
		print("World pixel size tests passed.")
	quit(1 if failures else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
