extends SceneTree
## Pictures of the hours of the people and of the herd in Fernwood, in the running game,
## with a temporary save, into an existing folder.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_evening.gd -- <folder> [names]
##
## Without names it takes all of SHOTS.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

## Answer at the farms, day, seconds, where the player stands, how long that
## lasts, and whether they press the key then.
const SHOTS: Dictionary[String, Array] = {
	"town-evening": ["", 2, 470.0, Vector2(400, 460)],
	"town-night": ["", 2, 640.0, Vector2(400, 460)],
	"town-rain": ["", 2, 180.0, Vector2(400, 460)],
	"town-walks": ["", 2, 509.0, Vector2(560, 500), 3.0],
	"town-knock": ["", 2, 640.0, Vector2(225, 384), 0.8, true],
	"mill-night": ["", 2, 640.0, Vector2(700, 460)],
	"clinic-night": ["", 2, 640.0, Vector2(470, 910)],
	"farm-day": ["", 2, 320.0, Vector2(-2560, 350)],
	"farm-rain": ["", 2, 180.0, Vector2(-2560, 350)],
	"farm-night": ["", 2, 640.0, Vector2(-2560, 350)],
	"orchard-rain": ["", 2, 180.0, Vector2(-4640, 1620)],
	"drove-undecided": ["", 2, 380.0, Vector2(1500, 830)],
	"drove-through-1": ["through", 2, 372.0, Vector2(1500, 810), 2.0],
	"drove-through-2": ["through", 2, 379.4, Vector2(1500, 810), 7.0],
	"drove-through-3": ["through", 2, 379.4, Vector2(1240, 810), 19.0],
	"drove-around-1": ["around", 5, 380.0, Vector2(1500, 830)],
	"drove-around-2": ["around", 12, 380.0, Vector2(1500, 830)],
	"drove-lane-1": ["lane", 2, 370.0, Vector2(1500, 810), 1.0],
	"drove-lane-2": ["lane", 2, 373.0, Vector2(1500, 810), 4.0],
}

var _folder: String
var _path: String


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var arguments := DrawSeldom.words()
	_folder = arguments[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_evening_pictures")
	_path = temporary.get_current_dir().path_join("save.json")
	for shot: String in SHOTS:
		if DrawSeldom.wants(shot) and (arguments.size() == 1 or shot in arguments):
			await _shoot(shot)
	temporary = null
	quit()


func _shoot(shot: String) -> void:
	var goes: String = SHOTS[shot][0]
	var main := _start(goes)
	main.session.clock.day = SHOTS[shot][1]
	main.session.clock.seconds = SHOTS[shot][2]
	main.session.clock.turned.emit()
	main.world.place_player(SHOTS[shot][3])
	# The moss grows only while nobody looks.
	main.world.get_node("Drove")._show_moss(true)
	main.world.player.face("down")
	await create_timer(SHOTS[shot][4] if SHOTS[shot].size() > 4 else 0.8).timeout
	if SHOTS[shot].size() > 5:
		main.world.player.face("up")
		main.world.try_interact()
		await create_timer(0.4).timeout
	await DrawSeldom.save(self, _folder.path_join(shot + ".png"))
	main.free()


func _start(goes: String) -> Main:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	if not goes.is_empty():
		facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
		PathDecision.make(facts, goes)
		facts.set_fact(DroveWalk.ALONE_SINCE, 1)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	return main
