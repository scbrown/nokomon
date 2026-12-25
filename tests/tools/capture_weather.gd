extends SceneTree
## The hours and the rain in Brassleaf and Fernwood, as the player sees them, in the
## main scene with a temporary save:
##
##     godot --path . --script res://tests/tools/capture_weather.gd -- <folder>
##
## Words after the folder choose the pictures whose names contain one of them.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const TOWN := Vector2(560, 560)
const FOREST := Vector2(1165, 600)
const POOL := Vector2(1470, 860)
const FARMS := FarmsLayout.CORNER + Vector2(2700, 850)
## Name, day, seconds, where the player stands, and facts of the world.
const SHOTS: Array[Array] = [
	["brassleaf-morning", 2, 15, TOWN, {}], ["fernwood-morning", 2, 15, FOREST, {}],
	["brassleaf-day", 2, 320, TOWN, {}], ["fernwood-day", 2, 320, FOREST, {}],
	["brassleaf-evening", 2, 480, TOWN, {}], ["fernwood-evening", 2, 480, FOREST, {}],
	["brassleaf-night", 2, 660, TOWN, {}], ["fernwood-night", 2, 660, FOREST, {}],
	["brassleaf-rain", 2, 180, TOWN, {}], ["fernwood-rain", 2, 180, FOREST, {}],
	["brassleaf-night-rain", 3, 640, TOWN, {}], ["fernwood-night-rain", 3, 640, FOREST, {}],
	["brassleaf-night-with-water", 2, 660, TOWN, {WaterDecision.FACT: WaterDecision.TOWN}],
	["pool-choked", 2, 320, POOL, {}],
	["pool-without-water", 2, 320, POOL, {WaterDecision.FACT: WaterDecision.TOWN, &"pool_snags_cleared": 3, &"brackenewt_joined": true}],
	["pool-rain", 2, 180, POOL, {&"pool_snags_cleared": 3, &"brackenewt_joined": true}],
	["pool-night-glow", 3, 640, POOL, {&"pool_snags_cleared": 3, &"brackenewt_joined": true, &"adaptation_glow": true}],
	["farms-night-glow", 2, 660, FARMS, {&"farms_found": true, &"adaptation_glow": true}],
	["farms-night", 2, 660, FARMS, {&"farms_found": true}], ["farms-rain", 2, 180, FARMS, {&"farms_found": true}],
	["sanctuary-evening", 2, 480, Vector2.ZERO, {}],
	["sanctuary-night-glow", 2, 660, Vector2.ZERO, {&"adaptation_glow": true}],
	["fernwood-rain-less-movement", 2, 180, FOREST, {}],
]

var main: Main
var _temporary: DirAccess


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var folder := DrawSeldom.words()[0]
	root.size = Vector2i(1280, 720)
	var words := Array(DrawSeldom.words().slice(1))
	var is_wanted := func(shot: String) -> bool:
		return DrawSeldom.wants(shot) and (words.is_empty() or words.any(func(word: String) -> bool: return shot.contains(word)))
	for shot in SHOTS:
		if not is_wanted.call(shot[0]):
			continue
		await _start(shot[4], shot[1], shot[2])
		if shot[3] == Vector2.ZERO:
			main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_BACK_STEP + Vector2(0, -20)), "down")
		else:
			main.world.place_player(shot[3])
		if shot[0].ends_with("less-movement"):
			Settings.shaking_and_flashes = false
		main.world._wild._safe_seconds = 100.0
		for frame in 90:
			await physics_frame
		await _save(folder.path_join(shot[0] + ".png"))
		main.free()
	if not is_wanted.call("bed"):
		_temporary = null
		quit()
		return
	# The bed asks, and then it is evening.
	await _start({}, 1, 100)
	main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BEDSIDE), "down")
	for frame in 30:
		await physics_frame
	main.world.try_interact()
	await _save(folder.path_join("bed.png"))
	main.free()
	_temporary = null
	quit()


func _start(facts: Dictionary, day: int, seconds: float) -> void:
	_temporary = DirAccess.create_temp("nokomon_weather_pictures")
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_temporary.get_current_dir().path_join("save.json"))
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	for key: StringName in facts:
		main.session.world_state.set_fact(key, facts[key])
	main.session.clock.day = day
	main.session.clock.seconds = seconds
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	await process_frame


func _save(path: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, path)
