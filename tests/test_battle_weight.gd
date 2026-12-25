extends SceneTree
## A blow has weight and costs no time: every event is played as fast as it was before
## there were poses, a key skips it, a strong hit looks different from a weak one, and
## the player can turn off all shaking and flashes.

## How long an event of each kind took before: its motion and then its line.
const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const MOTION_BEFORE: Dictionary[StringName, float] = {
	&"entered": 0.3, &"left": 0.3, &"move": 0.32, &"damage": 0.45, &"heal": 0.45, &"fainted": 0.45,
}
const LINE_BEFORE := 0.45
const LETTER_BEFORE := 0.012

var failures := 0
var _main: Main
var _screen: BattleScreen
## What was seen while events were played.
var _poses: Array[Array] = [[], []]
var _impacts: Array[String] = []
var _first_impact_frame := -1
var _farthest := [0.0, 0.0]
var _brightest := 1.0
var _shaken := false
var _tag_seen := false
var _shadow_went := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	process_frame.connect(_watch)
	await process_frame
	Settings.shaking_and_flashes = true
	await _begin(BattleState.Kind.WILD)
	_expect(_tag_seen, "a tag calls the player's creature")
	await _test_blows()
	await _test_instinct()
	await _test_time()
	await _test_skip()
	await _test_calm()
	await _end()
	await _begin(BattleState.Kind.WILD, &"mossling")
	await _test_way_back()
	await _end()
	await _begin(BattleState.Kind.GUARDIAN)
	_expect(_shaken, "the guardian lands heavily")
	await _end()
	Sound.fall_silent()
	_main.free()
	print("battle weight: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_blows() -> void:
	var pushed: Array[float] = []
	for effectiveness: float in [2.0, 1.0, 0.5]:
		_forget()
		await _play([_move(0, &"brook_spout"), _damage(1, &"brook_spout", effectiveness, 9)])
		_expect(_poses[0] == [&"windup", &"strike", &"back", &""], "winding up, striking, back again: %s" % [_poses[0]])
		_expect(_poses[1] == [&"hit", &""], "hit, back again: %s" % [_poses[1]])
		_expect(_shadow_went, "and its shadow with it")
		_expect(_farthest[0] >= BattleActor.DASH * 0.8, "it goes to the other one (%.0f)" % _farthest[0])
		_expect(_screen.actors[0]._offset == Vector2.ZERO and _screen.actors[1]._offset == Vector2.ZERO, "both stand in their places")
		_expect(_shaken == (effectiveness > 1.0), "x%s: the view shakes only for a strong hit" % effectiveness)
		var expected: Array[String] = []
		if effectiveness != 1.0:
			expected.append("hit_strong" if effectiveness > 1.0 else "hit_weak")
		_expect(_impacts == expected, "x%s looks like %s" % [effectiveness, _impacts])
		_expect(_screen.cards[1].hp_bar.hp == 9.0, "and the HP are gone")
		pushed.append(_farthest[1])
	_expect(pushed[0] > pushed[1] and pushed[1] > pushed[2], "the better it works, the further it pushes: %s" % [pushed])
	_forget()
	await _play([_damage(1, &"scorched", 1.0, 8)])
	_expect(_poses[1] == [&"hit", &""] and _farthest[1] == 0.0, "a status hurts and pushes nobody")
	_forget()
	await _play([_damage(1, &"brook_spout", 1.0, 0), BattleEvent.new(&"fainted", 1)])
	_expect(_poses[1].slice(0, 2) == [&"hit", &"spent"], "whoever is spent does not stand up again: %s" % [_poses[1]])
	_expect(not _screen.actors[1].visible, "and is gone")
	await _play([BattleEvent.new(&"entered", 1, {"index": 0, "hp": 20, "status": &""})])
	_expect(_screen.actors[1].visible and _screen.actors[1].portrait.modulate.a == 1.0, "until it comes in again")


## A creature with frames of its own for it is seen going home, and that costs no time.
func _test_way_back() -> void:
	_forget()
	var blow: Array[BattleEvent] = [_move(0, &"leaf_flick"), _damage(1, &"leaf_flick", 1.0, 9)]
	var seconds := await _play(blow)
	_expect(_poses[0] == [&"windup", &"strike", &"back", &""], "it winds up, strikes, goes back: %s" % [_poses[0]])
	_screen.actors[0].stand(_creature(&"brackenewt"))
	var without := await _play(blow)
	_expect(absf(seconds - without) < 0.05, "%.2f seconds, and %.2f without" % [seconds, without])


func _test_instinct() -> void:
	_forget()
	var dew := BattleEvent.new(&"move", 0, {"move": &"dew_rest", "kind": OpponentChoice.RECOVER})
	await _play([dew, BattleEvent.new(&"heal", 0, {"amount": 3, "hp": 20, "cause": &"dew_rest"}), _move(1, &"soot_kick")])
	_expect(_poses[0] == [&"instinct", &""], "one pose for the Instinct and what it does: %s" % [_poses[0]])


func _test_time() -> void:
	var events: Array[BattleEvent] = [
		_move(0, &"brook_spout"), _damage(1, &"brook_spout", 2.0, 9), _damage(1, &"brook_spout", 0.5, 8),
		BattleEvent.new(&"move", 1, {"move": &"soot_kick", "kind": OpponentChoice.GUARD}),
		BattleEvent.new(&"heal", 1, {"amount": 9, "hp": 18, "cause": &"dew_rest"}),
		BattleEvent.new(&"left", 0, {"index": 0}),
		BattleEvent.new(&"entered", 0, {"index": 0, "hp": 20, "status": &""}),
		BattleEvent.new(&"fainted", 1),
		BattleEvent.new(&"entered", 1, {"index": 0, "hp": 20, "status": &""}),
	]
	for event in events:
		var line := BattleText.sentence(event, _screen._names[event.side], _screen._names[1], "")
		var before: float = MOTION_BEFORE[event.kind] + LINE_BEFORE + LETTER_BEFORE * line.length()
		if event.data.get("kind") == OpponentChoice.GUARD:
			# The guardian only changed its stance.
			before -= MOTION_BEFORE[event.kind]
		var seconds := await _play([event])
		_expect(seconds <= before + 0.001, "%s takes %.2f seconds and took %.2f" % [event.kind, seconds, before])


## Each new press ends one event; holding the key only hurries.
func _test_skip() -> void:
	for press: Callable in [_key, _pad, _click]:
		var state := {"over": false}
		var play := func() -> void:
			await _play([_move(0, &"brook_spout"), _damage(1, &"brook_spout", 2.0, 5), BattleEvent.new(&"guarded", 0, {"factor": 0.5})])
			state.over = true
		play.call()
		await process_frame
		var lines: Array[String] = [_line()]
		for time in 3:
			_expect(not state.over, "%s: still playing" % press.get_method())
			await press.call()
			lines.append(_line())
		_expect(state.over, "%s: three presses skip three events" % press.get_method())
		_expect(lines[0] != lines[1] and lines[1] != lines[2], "%s: one each: %s" % [press.get_method(), lines])
		_expect(_screen.cards[1].hp_bar.hp == 5.0, "%s: nothing is lost" % press.get_method())
		for actor in _screen.actors:
			_expect(actor.portrait.pose.is_empty() and actor._offset == Vector2.ZERO, "%s: both stand still" % press.get_method())


func _test_calm() -> void:
	# The light and the shaking of the test before are over.
	await create_timer(1.0).timeout
	Settings.shaking_and_flashes = false
	_forget()
	await _play([_move(0, &"brook_spout"), _damage(1, &"brook_spout", 2.0, 4)])
	_expect(not _shaken and _brightest == 1.0, "without shaking and flashes there are none (%.2f)" % _brightest)
	_expect(_impacts == (["hit_strong"] as Array[String]) and _first_impact_frame == 1, "but a strong hit is still seen")
	_expect(_poses[1] == [&"hit", &""], "with its pose")
	Settings.shaking_and_flashes = true
	_forget()
	await _play([_damage(1, &"brook_spout", 2.0, 3)])
	_expect(_shaken and _brightest > 1.0 and _first_impact_frame == 0, "with them there are both")


func _move(side: int, id: StringName) -> BattleEvent:
	return BattleEvent.new(&"move", side, {"move": id, "kind": OpponentChoice.STRIKE})


func _damage(side: int, cause: StringName, effectiveness: float, hp: int) -> BattleEvent:
	return BattleEvent.new(&"damage", side, {"amount": 3, "hp": hp, "cause": cause, "effectiveness": effectiveness})


## Returns how long it took, without the last two frames: a tween ends somewhere within
## a frame, and that is seen here in the next one. On a busy computer they are long.
func _play(events: Array[BattleEvent]) -> float:
	var state := {"over": false}
	var play := func() -> void:
		await _screen._play(events, "")
		state.over = true
	_screen._close_menu()
	play.call()
	var frames: Array[float] = [0.0, 0.0]
	while not state.over:
		await process_frame
		frames.append(root.get_process_delta_time())
	return frames.slice(0, -2).reduce(func(sum: float, frame: float) -> float: return sum + frame, 0.0)


func _forget() -> void:
	_poses = [[], []]
	_impacts.clear()
	_first_impact_frame = -1
	_farthest = [0.0, 0.0]
	_brightest = 1.0
	_shaken = false
	_tag_seen = false
	_shadow_went = false


func _watch() -> void:
	if not _screen.visible:
		return
	_shaken = _shaken or _screen._shake != Vector2.ZERO
	_tag_seen = _tag_seen or _screen._tag.visible
	if _screen._tag.visible:
		_expect_undistorted(_screen._tag)
	var shadow := _screen.actors[0]._shadow
	var shadow_moved := shadow.position.x - BattleActor.SHADOW.x * shadow.scale.x
	_shadow_went = _shadow_went or shadow_moved >= BattleActor.DASH * 0.8
	for side in 2:
		var actor := _screen.actors[side]
		var pose := actor.portrait.pose
		if _poses[side].is_empty() and pose.is_empty():
			pass
		elif _poses[side].is_empty() or _poses[side][-1] != pose:
			_poses[side].append(pose)
		_farthest[side] = maxf(_farthest[side], absf(actor._offset.x))
		var color := actor.portrait.modulate
		_brightest = maxf(_brightest, maxf(color.r, maxf(color.g, color.b)))
		if actor._impact.visible:
			var strip := actor._impact.texture as AtlasTexture
			_expect_undistorted(actor._impact)
			var id := strip.atlas.resource_path.get_file().get_basename()
			if not _impacts.has(id):
				_impacts.append(id)
				_first_impact_frame = int(strip.region.position.x / strip.region.size.x)


func _expect_undistorted(picture: TextureRect) -> void:
	var region := (picture.texture as AtlasTexture).region.size
	_expect(picture.size == region, "%s is drawn as large as %s" % [region, picture.size])


func _line() -> String:
	return _screen._label_of(_screen._message).text


func _begin(kind: BattleState.Kind, own := &"brackenewt") -> void:
	_forget()
	_main.session.party.assign([_creature(own)])
	_main.world.battle([_creature(&"cindervole")] as Array[CreatureInstance], kind)
	while _screen.menu.get_child_count() == 0:
		await process_frame


func _end() -> void:
	_screen.state._finish(&"withdrawn")
	_screen._chosen.emit(BattleAction.withdraw())
	while _screen.visible:
		await process_frame
	await process_frame


func _creature(id: StringName) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), 8)


func _key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.keycode = KEY_F
		event.pressed = pressed
		await _send(event)


func _pad() -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		await _send(event)


func _click() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(600, 300)
		event.pressed = pressed
		await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	for frame in 2:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
