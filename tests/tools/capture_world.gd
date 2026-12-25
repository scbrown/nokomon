extends SceneTree
## Town, forest edge, pool and Hollow entrance as the player sees them, in the
## main scene with a temporary save, at 1280 x 720 and 640 x 360:
##
##     godot --path . --script res://tests/tools/capture_world.gd -- <folder>
##
## With "map" as a second word: also the whole world in one picture, map.png.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(640, 360)]
const SHOTS := {
	"town": Vector2(430, 500),
	"clinic": Vector2(700, 852),
	"forest-edge": Vector2(1020, 516),
	"pool": Vector2(1470, 840),
	"hollow-entrance": Vector2(1842, 540),
}

var main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var words := DrawSeldom.words()
	var temporary := DirAccess.create_temp("nokomon_world_pictures")
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	# Nobody moves, so that every run takes the same pictures.
	main.world._wild.set_physics_process(false)
	for size in SIZES:
		root.size = size
		for shot: String in SHOTS:
			main.world.place_player(SHOTS[shot])
			await _save(words[0].path_join("%s-%d.png" % [shot, size.x]))
	if words.size() > 1:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = ExplorationWorld.WORLD_SIZE
		main.get_node("Interface/Hud").hide()
		main.world.place_player(Vector2(430, 500))
		# The camera of the world never shows people this small.
		var above := Camera2D.new()
		above.position = ExplorationWorld.WORLD_SIZE / 2
		above.zoom = Vector2.ONE / root.content_scale_factor
		main.world.add_child(above)
		above.make_current()
		await _save(words[0].path_join("map.png"))
	main.free()
	temporary = null
	quit()


func _save(path: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, path)
