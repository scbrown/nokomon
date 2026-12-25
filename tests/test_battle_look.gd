extends SceneTree
## What a battle looks like: every kind of event has an effect or is listed as
## having none, the place comes from where the player stands, the guardian shows
## its stance before the player chooses, the rival is seen, and nothing flickers.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const EVENT_SCRIPT := "res://src/battle/engine/battle_event.gd"
const ENGINE_SCRIPT := "res://src/battle/engine/battle_state.gd"
## Of each kind that has an effect, one event that shows it and which it is.
const SHOWN := {
	&"damage": [{"cause": &"brook_spout"}, "affinity_water"],
	&"heal": [{"amount": 4}, "heal"],
	&"recovering": [{"turns": 3}, "heal"],
	&"stage": [{"change": -1}, "stat_down"],
	&"status": [{"status": &"rooted"}, "status_rooted"],
	&"missed": [{"status": &"drowsy"}, "status_drowsy"],
	&"status_blocked": [{"status": &"poisoned", "trait": &"spring_fed"}, "guard"],
	&"guarded": [{}, "guard"],
	&"counter_charged": [{}, "stat_up"],
	&"hurrying": [{}, "stat_up"],
	&"welcome_ready": [{}, "heal"],
	&"fainted": [{}, "faint"],
	&"ended": [{"result": &"befriended"}, "befriended"],
}
## Events of these kinds where nothing has changed, so there is nothing to show.
const EMPTY := {
	&"heal": {"amount": 0},
	&"stage": {"change": 0},
	&"status_blocked": {"status": &"rooted", "trait": &""},
	&"ended": {"result": &"won"},
}
## Where the player stands, and what has to be around them.
const PLACES := {
	Vector2(1000, 500): "town",
	Vector2(1086, 500): "town",
	Vector2(1180, 430): "forest",
	Vector2(1900, 500): "forest",
	Vector2(1930, 500): "hollow",
	Vector2(2350, 512): "hollow",
	FarmsLayout.CORNER + Vector2(3300, 1800): "farms",
}
## A shine is gentle: this bright at most, and this often in a second.
const MAX_BRIGHTNESS := 1.5
const MAX_SHINES := 2.0

var failures := 0
var _main: Main
var _screen: BattleScreen


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_every_kind()
	_test_every_move()
	Engine.time_scale = 20.0
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	await _test_places()
	await _test_stance()
	await _test_rival()
	await _test_friend()
	await _test_no_flicker()
	_main.free()
	print("battle look: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The kinds are read from the engine, so a new one without an effect fails here.
func _test_every_kind() -> void:
	var kinds := _kinds()
	_expect(kinds.size() >= 17, "all kinds are found: %s" % [kinds])
	var documented := FileAccess.get_file_as_string(EVENT_SCRIPT)
	for kind in kinds:
		_expect(documented.contains("\n## %s " % kind), "%s is described in its script" % kind)
		_expect(SHOWN.has(kind) != BattleArt.WITHOUT_EFFECT.has(kind), "%s has an effect or is listed as having none" % kind)
	for kind: StringName in SHOWN:
		var id := BattleArt.effect_of(BattleEvent.new(kind, 0, SHOWN[kind][0]))
		_expect(id == SHOWN[kind][1], "%s shows %s, not %s" % [kind, SHOWN[kind][1], id])
		_expect(ResourceLoader.exists(BattleArt.EFFECT_FOLDER + id + ".png"), "the picture %s" % id)
	for kind: StringName in EMPTY:
		_expect(BattleArt.effect_of(BattleEvent.new(kind, 0, EMPTY[kind])).is_empty(), "%s without a change shows nothing" % kind)
	for kind in BattleArt.WITHOUT_EFFECT:
		_expect(kinds.has(kind) and BattleArt.effect_of(BattleEvent.new(kind, 0)).is_empty(), "%s has none" % kind)


func _kinds() -> Array[StringName]:
	var result: Array[StringName] = []
	var search := RegEx.create_from_string('_add\\(&"(\\w+)"')
	for found in search.search_all(FileAccess.get_file_as_string(ENGINE_SCRIPT)):
		if not result.has(StringName(found.get_string(1))):
			result.append(StringName(found.get_string(1)))
	return result


## Whatever the content does, there is a picture for it.
func _test_every_move() -> void:
	for move in ContentCatalog.moves():
		if not move.is_instinct:
			_expect_picture(BattleEvent.new(&"damage", 0, {"cause": move.id}), "a hit by %s" % move.id)
	for file in ResourceLoader.list_directory("res://src/data/statuses"):
		var status := StringName(file.get_basename())
		_expect_picture(BattleEvent.new(&"status", 0, {"status": status}), "being %s" % status)
		_expect_picture(BattleEvent.new(&"damage", 0, {"cause": status}), "losing HP from being %s" % status)


func _expect_picture(event: BattleEvent, what: String) -> void:
	_expect(ResourceLoader.exists(BattleArt.EFFECT_FOLDER + BattleArt.effect_of(event) + ".png"), "%s has an effect" % what)


## The same opponent everywhere, so only the place can make the difference.
func _test_places() -> void:
	for place: Vector2 in PLACES:
		_begin([_creature(&"mossling", 5)], [_creature(&"cindervole", 4)], BattleState.Kind.WILD, place)
		await _until_menu()
		var shown := _screen._backdrop.texture.resource_path.get_file()
		_expect(shown == "backdrop_%s.png" % PLACES[place], "%s at %s" % [shown, place])
		_screen.menu.get_node("Withdraw").pressed.emit()
		await _until_over()


func _test_stance() -> void:
	var guardian := _creature(&"antlermoth", 10)
	_begin([_creature(&"brackenewt", 9)], [guardian], BattleState.Kind.GUARDIAN, Vector2(2350, 512))
	await _until_menu()
	_expect(_screen.state.enemy_intent() == &"strike", "unhurt, it strikes")
	_expect(_stance() == "stance", "and stands ready: %s" % _stance())
	# Tired out, it lowers its antlers. The player sees that before choosing.
	guardian.current_hp = int(guardian.max_hp() * 0.45)
	_screen._open_commands()
	_expect(_screen.state.enemy_intent() == &"guard" and _stance() == "lower", "it lowers its crown: %s" % _stance())
	await create_timer(1.0).timeout
	_expect(_stance() == "waiting", "and waits behind it: %s" % _stance())
	await _choose_technique()
	while _screen.actors[1].stance == "waiting":
		await process_frame
	_expect(_line().contains("will hit harder"), "the blow rouses it: %s" % _line())
	await _until_menu()
	_expect(_stance() == "stance" and _screen.state.enemy_intent() == &"strike", "now it hits back: %s" % _stance())
	_screen.state._finish(&"withdrawn")
	_screen._chosen.emit(BattleAction.withdraw())
	await _until_over()


func _test_rival() -> void:
	var opponents: Array[CreatureInstance] = [_creature(&"gloamoth", 2, "Lantern")]
	_begin([_creature(&"brackenewt", 12)], opponents, BattleState.Kind.RIVAL, Vector2(1000, 500))
	await process_frame
	_expect(_screen._rival.visible and _line() == Telling.BATTLES.corin, "he is there while he is told of: %s" % _line())
	for frame in 600:
		if _line() != Telling.BATTLES.corin:
			break
		await process_frame
	_expect(_screen._rival.visible and _line() == "Corin Vale sends out Lantern first.", "he sends it: %s" % _line())
	_expect(not _screen.actors[1].visible, "before it comes in")
	await _until_menu()
	for frame in 30:
		await process_frame
	_expect(not _screen._rival.visible, "he is gone while the player chooses")
	await _choose_technique()
	while _screen.visible and not _line().contains("won the battle"):
		if _screen.menu.get_child_count() > 0:
			await _choose_technique()
		await process_frame
	_expect(_screen._rival.visible, "he is there at the end")
	await _until_over()
	while _main.progress.visible or _main.dialogue.visible:
		await _press(KEY_F)
	# Nobody sends a wild creature.
	_begin([_creature(&"mossling", 5)], [_creature(&"cindervole", 4)], BattleState.Kind.WILD, Vector2(1000, 500))
	await process_frame
	_expect(not _screen._rival.visible, "he has nothing to do with wild creatures")
	await _until_menu()
	_screen.menu.get_node("Withdraw").pressed.emit()
	await _until_over()


func _test_friend() -> void:
	_main.session.inventory.add_item(ContentCatalog.item(&"moss_biscuit"), 3)
	_begin([_creature(&"cindervole", 5)], [_creature(&"mossling", 4)], BattleState.Kind.WILD, Vector2(1180, 430))
	await _until_menu()
	_screen.menu.get_node("Offer Food").pressed.emit()
	while not _line().contains("wants to travel"):
		await process_frame
	await process_frame
	_expect(_effect(1).ends_with("befriended.png"), "the heart is over the new friend: %s" % _effect(1))
	await _until_over()
	while _main.progress.visible or _main.dialogue.visible:
		await _press(KEY_ENTER)


## However fast the events are played, a creature brightens a little and seldom.
func _test_no_flicker() -> void:
	Engine.time_scale = 2.0
	_begin([_creature(&"mossling", 9)], [_creature(&"brackenewt", 9)], BattleState.Kind.WILD, Vector2(1180, 430))
	await _until_menu()
	Input.action_press("ui_accept")
	var seconds := 0.0
	var shines := [0, 0]
	var before := [1.0, 1.0]
	var brightest := 1.0
	for turn in 3:
		if _screen.menu.get_child_count() == 0:
			break
		await _choose_technique()
		while _screen.visible and _screen.menu.get_child_count() == 0:
			await process_frame
			seconds += root.get_process_delta_time()
			for side in 2:
				var color := _screen.actors[side].portrait.modulate
				var now := maxf(color.r, maxf(color.g, color.b))
				brightest = maxf(brightest, now)
				shines[side] += int(now > before[side])
				before[side] = now
	Input.action_release("ui_accept")
	_expect(shines[0] + shines[1] > 0 and brightest > 1.0, "a hit is seen")
	_expect(brightest <= MAX_BRIGHTNESS, "a gentle shine (%.2f)" % brightest)
	for side in 2:
		_expect(shines[side] <= ceilf(seconds * MAX_SHINES) + 1, "%d shines in %.1f seconds" % [shines[side], seconds])
	Engine.time_scale = 20.0
	if _screen.visible and _screen.menu.has_node("Withdraw"):
		_screen.menu.get_node("Withdraw").pressed.emit()
		await _until_over()


# --- What the screen shows ---


func _stance() -> String:
	return _screen.actors[1].portrait._motion


func _effect(side: int) -> String:
	return (_screen.actors[side]._effect.texture as AtlasTexture).atlas.resource_path


func _line() -> String:
	return _screen._label_of(_screen._message).text


# --- Playing ---


func _begin(party: Array[CreatureInstance], opponents: Array[CreatureInstance], kind: BattleState.Kind, place: Vector2) -> void:
	_main.session.party.assign(party)
	_main.world.place_player(place)
	_main.world.battle(opponents, kind)


func _choose_technique() -> void:
	_screen.menu.get_node("Techniques").pressed.emit()
	await process_frame
	(_screen.menu.get_child(0) as BattleButton).pressed.emit()
	await process_frame


func _until_menu() -> void:
	while _screen.visible and _screen.menu.get_child_count() == 0:
		await process_frame


func _until_over() -> void:
	while _screen.visible:
		await process_frame
	await process_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _creature(id: StringName, level: int, given_name := "") -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level, given_name)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
