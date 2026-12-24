extends SceneTree
## Srmimilghel in its clearing on the forest floor of Fernwood, by day, at night and in
## the rain, in the main scene with a temporary save, at 1280 x 720:
##
##     godot --path . --script res://tests/tools/capture_fernwood_floor.gd -- <folder>
##
## Nobody moves, so that two runs can be compared.

const PLAYER := Vector2(1290, 612)
## Day and seconds of the clock.
const SHOTS := {
	"day": [2, 320], "evening": [2, 480], "night": [2, 660], "rain": [2, 180], "night-rain": [3, 640],
}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	for shot: String in SHOTS:
		var temporary := DirAccess.create_temp("nokomon_floor_pictures")
		var main: Main = load("res://src/main/main.tscn").instantiate()
		main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
		main.session.world_state.set_fact(&"familiar_name", "Wick")
		main.session.clock.day = SHOTS[shot][0]
		main.session.clock.seconds = SHOTS[shot][1]
		root.add_child(main)
		main.world._camera.position_smoothing_enabled = false
		main.world._wild.set_physics_process(false)
		main.world.place_player(PLAYER)
		for frame in 60:
			await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(shot + ".png"))
		main.free()
	quit()
