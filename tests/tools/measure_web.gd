extends Node
## Runs inside an exported web game, added by measure_web.py as an autoload. Puts
## a save where the game looks for it, and prints once a second how many pictures
## were drawn, how long the scripts took and what each picture held. For scenes that a
## save cannot begin with, it starts a battle or opens the door to the sanctuary.

## Whoever comes out for a battle does so at every hour.
const OPPONENT := "Srmimilghel"

var _seconds := 0.0
var _drawn := 0
var _begin: String = ProjectSettings.get_setting("measure/begin", "")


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
	session.world_state.set_fact(FarmsLayout.FOUND, true)
	session.world_state.set_fact(&"battle_pace_explained", true)
	var hour: Vector2 = ProjectSettings.get_setting("measure/hour", Vector2(1, 0))
	session.clock.day = int(hour.x)
	session.clock.seconds = hour.y
	session.player_position = place
	session.store = SaveStore.new()
	session.save()


func _process(delta: float) -> void:
	if not _begin.is_empty():
		_begin_scene()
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


## Once the player can walk.
func _begin_scene() -> void:
	var main := get_tree().current_scene as Main
	if main == null or not main.is_node_ready() or not main.world.player.input_enabled:
		return
	match _begin:
		"battle":
			main.world.start_encounter(main.world.creature_named(OPPONENT))
		"sanctuary":
			main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_BACK_STEP + Vector2(-60, -30)), "down")
	_begin = ""
