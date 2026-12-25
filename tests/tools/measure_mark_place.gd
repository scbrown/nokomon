extends SceneTree
## How long ExplorationWorld.mark_place() takes, which runs in every frame: in microseconds
## for each call, the middle and the worst of 1,000 calls, at a few places. Late in the
## morning everybody is out. Run it with the steady clock so that the world stands still:
##
##     godot --headless --fixed-fps 60 --path . --script tests/tools/measure_mark_place.gd

const CALLS := 1000
const ROUNDS := 1

var main: Main
var world: ExplorationWorld


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder := DirAccess.create_temp("nokomon_measure_mark")
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(WorldClock.SECONDS_FACT, 240.0)
	main.save_store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	root.add_child(main)
	world = main.world
	world._wild._safe_seconds = INF
	for frame in 5:
		await process_frame
	world._wild.set_physics_process(false)
	var places := {
		"town, everybody out": _among(world.get_node("TownWater")),
		"farms, everybody out": _among(world.get_node("FarmFolk")),
		"pool": Vector2(1560, 820),
		"alone in the forest": Vector2(1500, 300),
	}
	for label: String in places:
		await _measure(label, places[label], false)
	await _measure("forest, every wild creature near", Vector2(1500, 300), true)
	main.free()
	folder = null
	quit()


## Where most of these people stand within reach of each other: beside the one who has the
## most others near.
func _among(feature: WorldFeature) -> Vector2:
	var folk: Folk = feature._folk
	var out: Array[Vector2] = []
	for id: StringName in folk._people:
		if folk.is_here(id):
			out.append(folk.step_of(id).place)
	var best := out[0]
	var most := -1
	for place in out:
		var near := out.filter(func(other: Vector2) -> bool: return other.distance_to(place) <= 120.0).size()
		if near > most:
			most = near
			best = place
	return best + Vector2(20, 0)


func _measure(label: String, place: Vector2, crowd: bool) -> void:
	world.place_player(place)
	world.player.face("left")
	if crowd:
		var index := 0
		for creature in world._creatures:
			creature.position = place + Vector2(30, 0).rotated(index * 0.7) - Vector2(0, VisibleCreature.GROUND)
			creature.is_in_sight = true
			creature.show()
			index += 1
	for frame in 3:
		await process_frame
	var times: Array[int] = []
	for round in ROUNDS:
		for call in CALLS:
			var started := Time.get_ticks_usec()
			world.mark_place()
			times.append(Time.get_ticks_usec() - started)
	times.sort()
	print("MEASURE %s: middle %d us, worst %d us, mark %s (%d calls)" % [label, times[times.size() / 2], times[-1], world.mark_place(), times.size()])
