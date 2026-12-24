extends SceneTree
## The signpost at the end of the path can be read, from every side and with Corin
## right beside it, and he can still be talked to.

const Sign := preload("res://src/world/features/fernwood_sign.gd")
const Rival := preload("res://src/world/features/rival.gd")
const TownWater := preload("res://src/world/features/town_water.gd")

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _settle()
	# Mossling stays at home, except where this test puts it.
	_main.world._wild.set_physics_process(false)

	_expect(SceneryLayout.TOWN.any(func(thing: Array) -> bool: return thing[0] == "signpost" and Vector2(thing[1], thing[2]) == Sign.POST), "it stands where the scenery draws it")
	for side: Vector2 in [Vector2(0, 21), Vector2(0, -33), Vector2(36, -6), Vector2(-27, -6)]:
		_expect(not _main.world._is_blocked(Sign.POST + side), "one can stand at %s" % side)
		_expect(await _speaker_at(Sign.POST + side) == "Signpost", "it is read from %s" % side)
	for side: Vector2 in [Vector2(-45, 0), Vector2(45, 6), Vector2(0, 36)]:
		_expect(await _speaker_at(Rival.ON_THE_PATH + side) == Rival.SPEAKER, "Corin answers at %s" % side)
	_expect(" ".join(Sign.LINES).contains("clinic") and " ".join(Sign.LINES).contains("Fernwood"), "it helps on the way")

	# A creature that stands nearer than the post gets the key, and one farther away does not.
	var mossling := _main.world.creature_named("Mossling")
	var reader := Sign.POST + Vector2(36, -6)
	for case: Array in [[Vector2(20, 0), false], [Vector2(60, 0), true]]:
		mossling.position = reader + case[0] - Vector2(0, VisibleCreature.GROUND)
		_main.world.place_player(reader)
		for frame in 4:
			await physics_frame
		_expect(mossling._player_nearby, "Mossling can be touched")
		_expect(_main.world.get_node("FernwoodSign").interact(reader) == case[1], "the nearest gets the key: Mossling at %s" % case[0])
		await _read_to_the_end()

	# The rails have been quiet for years: the porter's train is in the past.
	var porter: String = TownWater.LINES.porter[WaterDecision.UNDECIDED][0]
	_expect(await _speaker_at(PeopleDay.PEOPLE[&"porter"].way[0] + Vector2(0, 30)) == "Porter", "the porter answers")
	_expect(porter.contains("used to bring") and porter.contains("cold for years"), "of the past: " + porter)
	_main.free()
	print("fernwood sign: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Who answers the key here. Reads to the end.
func _speaker_at(place: Vector2) -> String:
	_main.world.place_player(place)
	await _settle()
	_main.world.try_interact()
	await _settle()
	var speaker := _main.dialogue._speaker.text if _main.dialogue.visible else ""
	await _read_to_the_end()
	return speaker


func _read_to_the_end() -> void:
	for line in 12:
		if not _main.dialogue.visible:
			break
		# The first answer of a question changes nothing.
		_main.dialogue._answered.emit(0)
		await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
