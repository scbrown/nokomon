extends SceneTree
## Plays whole battles through the real battle screen and prints how many seconds the
## events of a round take, from the choice until the player can choose again:
##
##     godot --headless --fixed-fps 60 --path . --script tests/tools/measure_rounds.gd
##
## Three players make the same choices: one presses nothing while the text plays, one
## taps the key a moment after each new line, and one holds it down. The battles are
## deterministic, so two versions of the game can be compared.

const PLAYERS: Array[String] = ["presses nothing", "taps", "holds"]
## Nobody presses sooner than this after a line has appeared.
const TAP_AFTER := 0.3
const MOST_ROUNDS := 40

var _main: Main
var _screen: BattleScreen


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	print("| Battle | Player | Rounds | Seconds for a round | The longest |\n| --- | --- | --- | --- | --- |")
	for player in PLAYERS:
		await _battle("a wild Cindervole", [_creature(&"cindervole", 6)], BattleState.Kind.WILD, player)
	for player in PLAYERS:
		var corin := ContentCatalog.encounter(&"corin_vale")
		await _battle("Corin", corin.create_party(), corin.kind, player)
	for player in PLAYERS:
		var guardian := ContentCatalog.encounter(&"hollow_guardian")
		await _battle("the guardian", guardian.create_party(), guardian.kind, player)
	_main.free()
	quit()


func _battle(what: String, opponents: Array[CreatureInstance], kind: BattleState.Kind, player: String) -> void:
	_main.session.party.assign([_creature(&"brackenewt", 9), _creature(&"mossling", 9), _creature(&"srmimilghel", 9)])
	_main.world.battle(opponents, kind)
	await _until_choice("holds")
	var rounds: Array[float] = []
	while _screen.visible and rounds.size() < MOST_ROUNDS:
		if _screen.state.needs_replacement():
			_press_first()
			await _until_choice("holds")
			continue
		_choose(rounds.size())
		rounds.append(await _until_choice(player))
	var sum: float = rounds.reduce(func(total: float, seconds: float) -> float: return total + seconds, 0.0)
	print("| %s | %s | %d | %.1f | %.1f |" % [what, player, rounds.size(), sum / rounds.size(), rounds.max()])
	while _screen.visible or _main.progress.visible or _main.dialogue.visible:
		await _key(true)
		await _key(false)


## Every fourth round the Instinct, otherwise one technique after the other.
func _choose(turn: int) -> void:
	var instinct: BattleButton = _screen.menu.get_node("Instinct")
	if turn % 4 == 3 and not instinct.disabled:
		instinct.pressed.emit()
		return
	(_screen.menu.get_node("Techniques") as BattleButton).pressed.emit()
	(_screen.menu.get_child(turn % 3) as BattleButton).pressed.emit()


func _press_first() -> void:
	for button: Node in _screen.menu.get_children():
		if button is BattleButton and not button.disabled:
			button.pressed.emit()
			return


## Returns how long it took.
func _until_choice(player: String) -> float:
	var seconds := 0.0
	var line := ""
	var shown := 0.0
	if player == "holds":
		await _key(true)
	while _screen.visible and _screen.menu.get_child_count() == 0:
		var delta := root.get_process_delta_time()
		seconds += delta
		shown += delta
		var words := _screen._label_of(_screen._message).text
		if words != line:
			line = words
			shown = 0.0
		if player == "taps" and shown >= TAP_AFTER:
			shown = -INF
			await _key(true)
			seconds += root.get_process_delta_time()
			await _key(false)
		else:
			await process_frame
	if player == "holds":
		await _key(false)
	return seconds


func _creature(id: StringName, level: int) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level)


func _key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.keycode = KEY_F
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame
