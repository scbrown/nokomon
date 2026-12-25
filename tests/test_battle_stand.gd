extends SceneTree
## At the first command of a battle every creature stands with its feet on the ring that the
## backdrop has painted for it: the middle of what it stands on is over the middle of the
## ring, and its lowest pixels on it. Frames that move by themselves may step a little aside.
## Upright, where a creature would be cut off at the edge of the view, it steps inwards on its
## ring instead, as far as it needs and the layout lets it, see BattleLayout.steps.
## For every species on both sides, side by side and upright, with the opening watched and
## with it skipped.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Where every backdrop has its two rings painted, in its own pixels, by side.
const PAINTED: Array[Vector2] = [Vector2(170, 222), Vector2(462, 183)]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	Engine.time_scale = 8.0
	root.min_size = Vector2i.ZERO
	var species := ContentCatalog.creatures().map(func(creature: CreatureDefinition) -> StringName: return creature.id)
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844)]:
		root.size = window
		for skipped in [false, true]:
			for index in species.size():
				await _stand(species[index], species[(index + 1) % species.size()], skipped)
	print("battle stand: %d failure(s)" % failures)
	quit(1 if failures else 0)


## `ours` is the player's creature, `theirs` the wild one.
func _stand(ours: StringName, theirs: StringName, skipped: bool) -> void:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	main.session.party.assign([CreatureInstance.new(ContentCatalog.creature(ours), 5)])
	var screen := main.battle
	var opponent := CreatureInstance.new(ContentCatalog.creature(theirs), 5)
	(func() -> void: await main._run_battle([opponent], BattleState.Kind.WILD)).call()
	var frames := 0
	while (screen.menu.get_child_count() == 0 or screen._settling > 0.0) and frames < 3000:
		if skipped and frames % 4 == 0:
			_key(KEY_ENTER)
		frames += 1
		await process_frame
	var how := "%dx%d%s" % [root.size.x, root.size.y, ", skipped" if skipped else ""]
	_expect(screen.menu.get_child_count() > 0, "%s: the first command" % how)
	for side in [BattleState.PLAYER, BattleState.OPPONENT]:
		var actor := screen.actors[side]
		var layout := screen._layout
		var ring := PAINTED[side] - Vector2(layout.cut, 0) + layout.field.position
		var label := "%s, %s: %s" % [[ours, theirs][side], ["the player's", "the wild one"][side], how]
		var inwards := 1.0 if side == BattleState.PLAYER else -1.0
		var behind := layout.feet[side].x if side == BattleState.PLAYER else layout.view.x - layout.feet[side].x
		var step := clampf(actor.reach_behind() - behind, 0.0, layout.steps[side])
		_expect(absf(actor.position.x - layout.feet[side].x - inwards * step) < 0.01, "%s steps %.1f inwards: %s" % [label, step, actor.position - layout.feet[side]])
		var feet := actor.position + feet_of(actor) - ring - Vector2(inwards * step, 0)
		var animated := ContentCatalog.creature([ours, theirs][side]).battle_motion != null
		var room := 16.0 if animated else maxf(3.0, actor.reach.x * 0.08)
		_expect(actor.visible and absf(feet.x) <= room, "%s stands over its ring: %s, at most %.1f" % [label, feet, room])
		_expect(absf(feet.y) <= 2.0, "%s stands on the ground: %s" % [label, feet])
	main.free()
	await process_frame


## Where the middle of the lowest rows of the shown picture is, from the feet of the actor.
static func feet_of(actor: BattleActor) -> Vector2:
	var portrait := actor.portrait
	var image := portrait.texture.get_image()
	var used := image.get_used_rect()
	var middle := Vector2(_ground_middle(image, used), used.end.y)
	var per_pixel := portrait.size / portrait.texture.get_size()
	return portrait.position + middle * per_pixel * portrait.scale


## The middle of the opaque pixels in the lowest eighth of what is drawn.
static func _ground_middle(image: Image, used: Rect2i) -> float:
	var rows := maxi(2, ceili(used.size.y / 8.0))
	var left := INF
	var right := -INF
	for y in range(used.end.y - rows, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a > 0.0:
				left = minf(left, x)
				right = maxf(right, x + 1)
	return (left + right) / 2.0


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
