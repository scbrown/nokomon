extends SceneTree
## Plays the same turns through the real battle screen and prints how long each takes,
## from the choice until the player can choose again:
##
##     godot --headless --fixed-fps 60 --path . --script tests/tools/measure_turns.gd
##
## The battles are deterministic, so two versions of the game can be compared line by line.

const EVERYBODY: Array[StringName] = [
	&"ampust", &"srmimilghel", &"mossling", &"cindervole", &"gloamoth", &"brackenewt",
	&"mossbarrow", &"kilnvole", &"mirewarden", &"antlermoth",
]
const LEVEL := 8

var _main: Main
var _screen: BattleScreen
var _total := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	print("| Turn | Seconds |\n| --- | --- |")
	for id in EVERYBODY:
		await _turn("%s strikes" % id, id, &"srmimilghel", "Techniques")
	for id in EVERYBODY:
		await _turn("%s uses its Instinct" % id, id, &"srmimilghel", "Instinct")
	await _turn("a hit that works very well", &"brackenewt", &"cindervole", "Techniques")
	await _turn("a hit that does not do much", &"mossling", &"cindervole", "Techniques")
	await _turn("a switch", &"mossling", &"cindervole", "Switch")
	await _turn("a hit that ends the battle", &"mirewarden", &"cindervole", "Techniques", 1)
	print("| together | %.2f |" % _total)
	_main.free()
	quit()


func _turn(what: String, who: StringName, opponent: StringName, command: String, opponent_hp := 0) -> void:
	_main.session.party.assign([_creature(who), _creature(&"brackenewt")])
	var other := _creature(opponent)
	if opponent_hp > 0:
		other.current_hp = opponent_hp
	_main.world.battle([other] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _until_choice()
	(_screen.menu.get_node(command) as BattleButton).pressed.emit()
	if command != "Instinct":
		for button: BattleButton in _screen.menu.get_children():
			if not button.disabled:
				button.pressed.emit()
				break
	var seconds := await _until_choice()
	_total += seconds
	print("| %s | %.2f |" % [what, seconds])
	if _screen.visible:
		(_screen.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	while _screen.visible or _main.progress.visible or _main.dialogue.visible:
		# Whatever comes after a battle is not measured.
		await _key(KEY_F)


## Returns how long it took.
func _until_choice() -> float:
	var seconds := 0.0
	while _screen.visible and _screen.menu.get_child_count() == 0:
		await process_frame
		seconds += root.get_process_delta_time()
	return seconds


func _creature(id: StringName) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), LEVEL)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
