extends SceneTree
## Pictures of what a battle looks like in the running game, into an existing
## folder. Give one or more of: places, effects, stance, rival.
##
##     godot --path . --resolution 1280x720 --script tests/tools/capture_battle_look.gd -- /tmp/pictures places stance
##
## "film" plays one turn against the guardian for --write-movie turn.avi --fixed-fps 20.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const PLACES := {"town": Vector2(1000, 500), "forest": Vector2(1360, 740), "hollow": Vector2(2350, 512)}
## Events as the engine sends them, shown on the side they happen to.
const EVENTS: Array[Array] = [
	[&"damage", 0, {"amount": 9, "hp": 40, "cause": &"soot_kick", "effectiveness": 1.0}, "hit-fire"],
	[&"damage", 1, {"amount": 9, "hp": 20, "cause": &"brook_spout", "effectiveness": 2.0}, "hit-water"],
	[&"damage", 0, {"amount": 9, "hp": 30, "cause": &"antler_sweep", "effectiveness": 1.0}, "hit-beast"],
	[&"heal", 0, {"amount": 9, "hp": 39, "cause": &"dew_rest"}, "healing"],
	[&"status", 1, {"status": &"rooted"}, "status-rooted"],
	[&"damage", 1, {"amount": 3, "hp": 17, "cause": &"scorched", "effectiveness": 1.0}, "loses-to-scorched"],
	[&"stage", 1, {"stat": "attack", "change": -1, "stage": -1, "cause": &"stoke"}, "stage-down"],
	[&"stage", 0, {"stat": "speed", "change": 1, "stage": 1, "cause": &"stoke"}, "stage-up"],
	[&"guarded", 0, {"factor": 0.5}, "guard"],
	[&"missed", 1, {"move": &"soot_kick", "status": &"drowsy"}, "missed-drowsy"],
	[&"fainted", 1, {}, "faint"],
]

var _folder := ""
var _main: Main
var _screen: BattleScreen


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	for part in args.slice(1):
		await call("_" + part)
	quit()


func _places() -> void:
	for place: String in PLACES:
		_begin(_wild(), BattleState.Kind.WILD, place)
		await _until_menu()
		await _save("place-" + place)
		await _leave()


func _effects() -> void:
	_begin(_wild(), BattleState.Kind.WILD, "forest")
	await _until_menu()
	_screen._close_menu()
	for shown in EVENTS:
		var event := BattleEvent.new(shown[0], shown[1], shown[2])
		_screen._play([event] as Array[BattleEvent], "")
		# The third of four pictures is the strongest.
		await _seconds(0.25)
		await _save("effect-" + shown[3])
		while _screen._message.visible:
			await process_frame
	_screen._chosen.emit(BattleAction.withdraw())
	while _screen.visible:
		await process_frame
	# The real way to a friend.
	_begin([_creature(&"mossling", 4)], BattleState.Kind.WILD, "forest")
	await _until_menu()
	_press("Offer Food")
	while not _line().contains("wants to travel"):
		await process_frame
	await _seconds(0.25)
	await _save("effect-befriended")


func _stance() -> void:
	var guardian := _creature(&"antlermoth", 10)
	_begin([guardian], BattleState.Kind.GUARDIAN, "hollow")
	await _until_menu()
	await _save("guardian-1-roused")
	guardian.current_hp = int(guardian.max_hp() * 0.45)
	_screen.cards[1].set_hp(guardian.current_hp)
	_screen._open_commands()
	await _save("guardian-2-waiting")
	_press("Techniques")
	(_screen.menu.get_child(0) as BattleButton).pressed.emit()
	while not _line().contains("harder"):
		await process_frame
	await _seconds(0.25)
	await _save("guardian-3-struck")
	_main.queue_free()


func _rival() -> void:
	_begin([_creature(&"gloamoth", 2, "Lantern")], BattleState.Kind.RIVAL, "town")
	await _seconds(0.6)
	await _save("rival-1-start")
	while not _line().contains("Lantern comes"):
		await process_frame
	await _seconds(0.5)
	await _save("rival-2-lantern")
	while not _line().contains("won the battle"):
		if _screen.menu.get_child_count() > 0:
			_press("Techniques")
			(_screen.menu.get_child(0) as BattleButton).pressed.emit()
		await process_frame
	await _seconds(0.5)
	await _save("rival-3-end")
	while _screen.visible:
		await process_frame
	while _main.progress.visible or _main.dialogue.visible:
		await _key(KEY_F)


## One blow, then the guardian waits and the player holds back and heals.
func _film() -> void:
	var guardian := _creature(&"antlermoth", 10)
	guardian.current_hp = int(guardian.max_hp() * 0.5) + 6
	_begin([guardian], BattleState.Kind.GUARDIAN, "hollow")
	await _until_menu()
	await _seconds(1.0)
	_press("Techniques")
	await _seconds(0.8)
	(_screen.menu.get_child(0) as BattleButton).pressed.emit()
	await _until_menu()
	await _seconds(2.0)
	(_screen.menu.get_node("Instinct") as BattleButton).grab_focus()
	await _seconds(0.6)
	_press("Instinct")
	await _until_menu()
	await _seconds(1.5)


func _begin(opponents: Array[CreatureInstance], kind: BattleState.Kind, place: String) -> void:
	_main.session.party.assign([_creature(&"brackenewt", 9, "Puddle"), _creature(&"mossling", 8, "Button")])
	_main.world.place_player(PLACES[place])
	_main.world.battle(opponents, kind)


func _wild() -> Array[CreatureInstance]:
	return [_creature(&"cindervole", 6)]


func _creature(id: StringName, level: int, given_name := "") -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level, given_name)


func _leave() -> void:
	_press("Withdraw")
	while _screen.visible:
		await process_frame


func _press(id: String) -> void:
	(_screen.menu.get_node(id) as BattleButton).pressed.emit()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _line() -> String:
	return _screen._label_of(_screen._message).text


func _until_menu() -> void:
	while _screen.visible and _screen.menu.get_child_count() == 0:
		await process_frame


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	# The picture is of this very moment.
	paused = true
	for frame in 2:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
	paused = false
