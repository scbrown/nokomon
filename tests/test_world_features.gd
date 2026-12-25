extends SceneTree

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0


## Takes the interact key and blocks a square while `active`.
class Probe extends WorldFeature:
	const AREA := Rect2(1000, 500, 100, 100)
	const REACH := 90.0
	var active := true
	var presses := 0
	## Where it stands, as a person does.
	var at := Vector2.ZERO

	func mark_over(player_position: Vector2) -> Vector2:
		return WorldArt.over_person(at) if active and player_position.distance_to(at) <= REACH else NOBODY

	func interact(player_position: Vector2) -> bool:
		if mark_over(player_position) == NOBODY:
			return false
		presses += 1
		return true

	func blocks(position_value: Vector2) -> bool:
		return active and AREA.has_point(position_value)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var world := ExplorationWorld.new()
	root.add_child(world)
	var session := GameSession.new()
	# No opening scene, and light enough to walk into the Hollow.
	session.world_state.set_fact(&"familiar_name", "Wick")
	session.world_state.set_fact(&"adaptation_glow", true)
	var dialogue := DialogueBox.new()
	root.add_child(dialogue)
	world.add_features(session, dialogue)

	var scripts := 0
	for file_name in DirAccess.get_files_at(ExplorationWorld.FEATURES_FOLDER):
		if file_name.ends_with(".gd"):
			scripts += 1
			var feature := world.get_node_or_null(file_name.get_basename().to_pascal_case()) as WorldFeature
			_expect(feature != null, "%s is in the world" % file_name)
			if feature != null:
				_expect(feature.session == session and feature.world == world and feature.dialogue == dialogue, "%s has what it needs" % file_name)
	_expect(scripts > 0 and world._features.size() == scripts, "one feature for each script")

	# The nearer of a feature and a creature gets the interact key.
	var probe := Probe.new()
	world._features.append(probe)
	world.add_child(probe)
	var encounters: Array[StringName] = []
	world.battle_runner = func(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> StringName:
		_expect(opponents.size() == 1 and kind == BattleState.Kind.WILD, "one wild creature")
		encounters.append(opponents[0].definition.id)
		return &"won"
	var moss := world.creature_named("Mossling")
	world.place_player(moss.feet() + Vector2(30, 0))
	probe.at = world.player.position + Vector2(12, 0)
	for frame in 4:
		await physics_frame
	_expect(world.try_interact() and probe.presses == 1 and encounters.is_empty(), "a feature nearer than the creature takes the key")
	probe.at = world.player.position + Vector2(80, 0)
	_expect(world.try_interact() and probe.presses == 1 and encounters == ([&"mossling"] as Array[StringName]), "a creature nearer than the feature gets it")

	# The edge of the world, now with the Hollow.
	_expect(ExplorationWorld.WORLD_SIZE == Vector2i(2880, 1088), "world size")
	_expect(world.limit_step(Vector2(2800, 500), Vector2(9000, 500)) == Vector2(2868, 500), "right edge")
	_expect(world.limit_step(Vector2(50, 50), Vector2(-50, -50)) == Vector2(12, 60), "corner")
	# Whoever saved nearer to the upper edge, in the open, over a tree or in the nook.
	for saved: Vector2 in [Vector2(1200, 20), Vector2(1840, 14), Vector2(1900, 48), Vector2(1860, 20)]:
		var woken := world._into_the_open(saved)
		_expect(woken.y >= 60 and not world._is_blocked(woken) and woken.distance_to(saved) < 260, "saved at %s, wakes at %s" % [saved, woken])
	_expect(world._into_the_open(Vector2(430, 500)) == Vector2(430, 500), "and nobody else is moved")
	_expect(world._camera.limit_right == 2880, "the camera follows into the Hollow")
	world.place_player(Vector2(1900, 500))
	Input.action_press("move_right")
	for frame in 30:
		await physics_frame
	_expect(world.player.position.x > 1950, "the player walks into the Hollow: %s" % world.player.position)

	# A blocked place stops the player, who slides along its side.
	probe.active = true
	world.place_player(Vector2(980, 550))
	for frame in 30:
		await physics_frame
	_expect(world.player.position.x > 980 and world.player.position.x < 1000, "stopped at the side: %s" % world.player.position)
	Input.action_press("move_down")
	for frame in 90:
		await physics_frame
	Input.action_release("move_down")
	Input.action_release("move_right")
	_expect(world.player.position.x > 1000 and world.player.position.y >= 600, "slid around the corner: %s" % world.player.position)

	# If a place becomes blocked around the player, they can still walk out.
	world.place_player(Vector2(1050, 550))
	Input.action_press("move_left")
	for frame in 40:
		await physics_frame
	Input.action_release("move_left")
	_expect(world.player.position.x < 1000, "walked out: %s" % world.player.position)

	world.free()
	dialogue.free()
	print("world features: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
