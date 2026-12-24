extends "res://tests/fixtures/old_saves/old_save_test.gd"
## Wherever a game of an older version can have been closed, it goes on in the open. The
## ground.json of a version has all of its open ground; README.md beside it says how it is made.


func _more() -> void:
	for version: String in ["ef2a50cc", "37f21e93"]:
		_name = version
		await _wakes_in_the_open(version)


## Wherever one could stand in that version, a game goes on in the open and with a way to the
## town or the road. This is asked of the world itself, for a game in which every way is open.
func _wakes_in_the_open(version: String) -> void:
	var ground := _read(FOLDER + version + "/ground.json")
	DirAccess.copy_absolute(FOLDER + "ef2a50cc/name_given.json", _path)
	var session := GameSession.new()
	session.store = SaveStore.new(_path)
	session.continue_game()
	for fact: StringName in [Familiar.GLOW_FACT, Familiar.BURROW_FACT, &"tunnel_open", &"den_found", Familiar.TRACK_FACT, &"shelter_open", &"brackenewt_joined", &"rival_beaten", &"guardian_calmed"]:
		session.world_state.set_fact(fact, true)
	session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	session.save()
	await _start()
	var world := _main.world
	var step: float = ground.step
	for area: String in ["town", "farms"]:
		if not ground.has(area):
			continue
		var reached := _reached(TOWN if area == "town" else FarmsLayout.at(FarmsLayout.BY_ROAD_END), step)
		var bad: PackedStringArray = []
		for row: Array in ground[area]:
			for piece in range(1, row.size(), 2):
				for across in range(row[piece], row[piece + 1] + 1):
					var saved := Vector2(across, row[0]) * step
					var woken := world.waking_place(saved)
					if not _is_near(reached, woken, step):
						bad.append("%s -> %s" % [saved, woken])
		_expect(bad.is_empty(), "%d places in the %s from which nobody gets on: %s" % [bad.size(), area, bad.slice(0, 5)])
	_main.free()


func _reached(from: Vector2, step: float) -> Dictionary[Vector2i, bool]:
	var world := _main.world
	var seen: Dictionary[Vector2i, bool] = {Vector2i((from / step).round()): true}
	var open: Array[Vector2i] = seen.keys()
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + side
			var place := next * step
			if not seen.has(next) and world._inside_world(place, from) == place and not world._is_blocked(place):
				seen[next] = true
				open.append(next)
	return seen


## The place itself is open, and beside one that can be reached.
func _is_near(reached: Dictionary[Vector2i, bool], place: Vector2, step: float) -> bool:
	if _main.world._inside_world(place, place) != place or _main.world._is_blocked(place):
		return false
	var cell := Vector2i((place / step).floor())
	for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		if reached.has(cell + corner):
			return true
	return false
