extends SceneTree
## Pictures of the goal at the top of a phone while somebody is under it: held sideways and
## upright, by day and by night, in the clearing of Fernwood.
##
##     godot --path . --script res://tests/tools/capture_goal_over_somebody.gd -- <folder>
##
## Main is not the current scene here, so no save file is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const WINDOWS: Array[Vector2i] = [Vector2i(844, 390), Vector2i(390, 844)]
## Seconds of the clock.
const HOURS := {"day": 60.0, "night": 640.0}
## Upright the line is narrower, so the player stands where somebody is under it there too.
const PLACES := {Vector2i(844, 390): Vector2(1400, 560), Vector2i(390, 844): Vector2(1660, 1090)}

var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	root.min_size = Vector2i.ZERO
	Prompts.use_device(Prompts.Device.TOUCH, self)
	for window in WINDOWS:
		root.size = window
		for hour: String in HOURS:
			await _start(HOURS[hour])
			await DrawSeldom.save(self, DrawSeldom.words()[0].path_join("%dx%d-%s.png" % [window.x, window.y, hour]))
			print("%s %s: over somebody: %s" % [window, hour, _main.notice._covers_somebody()])
			_main.free()
	quit()


## With a first friend, before the pool is cleared.
func _start(seconds: float) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in [ContentCatalog.spawn(&"mossling").fact()]:
		_main.session.world_state.set_fact(fact, true)
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.clock.seconds = seconds
	_main.session.player_position = PLACES[root.size]
	root.add_child(_main)
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
	_main.world.place_player(PLACES[root.size])
	for frame in 40:
		await process_frame
