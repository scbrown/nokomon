extends SceneTree
## At the first command every creature stands on its painted ring, moving inwards only
## to fit an upright screen. Frames that move by themselves may step a little aside.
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
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844), Vector2i(360, 640)]:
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
		if root.size.y > root.size.x and actor.position.x != ring.x:
			var edge := actor.position.x if side == BattleState.PLAYER else layout.view.x - actor.position.x
			var margin := (root.size.x - layout.view.x) / 2.0
			_expect(edge > minf(ring.x, layout.view.x - ring.x), "%s moves inward" % label)
			_expect(is_equal_approx(edge + margin, actor.behind + BattleScreen.SHAKE), "%s stays near its ring" % label)
			ring.x = actor.position.x
		var feet := actor.position + feet_of(actor) - ring
		var animated := ContentCatalog.creature([ours, theirs][side]).battle_motion != null
		var room := 16.0 if animated else maxf(3.0, actor.reach.x * 0.08)
		_expect(actor.visible and absf(feet.x) <= room, "%s stands over its mark: %s, at most %.1f" % [label, feet, room])
		_expect(absf(feet.y) <= 2.0, "%s stands on the ground: %s" % [label, feet])
		_check_picture(actor.portrait, label)
	main.free()
	await process_frame


func _check_picture(portrait: CreaturePortrait, label: String) -> void:
	var frames := portrait._frames_playing()
	for frame in maxi(1, frames):
		var used := Rect2(portrait.texture.get_image().get_used_rect())
		var zoom := portrait.size / portrait.texture.get_size()
		var local := Rect2(used.position * zoom, used.size * zoom)
		var picture := root.get_stretch_transform() * portrait.get_global_transform_with_canvas() * local
		_expect(Rect2(Vector2.ZERO, root.size).encloses(picture), "%s fits throughout its stance: %s" % [label, picture])
		if frame + 1 < frames:
			portrait._process(portrait._seconds_of(portrait._frame) - portrait._elapsed + 0.001)


## Where the middle of what it stands on is in the picture that is drawn now, from the feet of
## the actor. The middle is the game's own rule, measured on that picture, not a copy of it.
static func feet_of(actor: BattleActor) -> Vector2:
	var portrait := actor.portrait
	var image := portrait.texture.get_image()
	var used := image.get_used_rect()
	var middle := Vector2(BattleActor.ground_middle(image, used), used.end.y)
	var per_pixel := portrait.size / portrait.texture.get_size()
	return portrait.position + middle * per_pixel * portrait.scale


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
