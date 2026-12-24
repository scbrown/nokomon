extends Node
## Runs inside an exported web game, added by measure_web.py as an autoload. Puts
## a save where the game looks for it, and prints once a second how many pictures
## were drawn, how long the scripts took and what each picture held.

var _seconds := 0.0
var _drawn := 0


func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var place: Vector2 = ProjectSettings.get_setting("measure/place", Vector2.ZERO)
	if place == Vector2.ZERO:
		return
	var session := GameSession.new()
	session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
	session.inventory.replace_entries([])
	session.world_state.set_fact(&"familiar_name", "Wick")
	session.world_state.set_fact(&"adaptation_glow", true)
	session.player_position = place
	session.store = SaveStore.new()
	session.save()


func _process(delta: float) -> void:
	_seconds += delta
	if _seconds < 1.0:
		return
	var drawn := Engine.get_frames_drawn()
	print("measure: ", JSON.stringify({
		"pictures": (drawn - _drawn) / _seconds,
		"steps": Performance.get_monitor(Performance.TIME_FPS),
		"script_ms": (Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
	}))
	_seconds = 0.0
	_drawn = drawn
