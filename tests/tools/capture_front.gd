extends SceneTree
## The picture of the public page: the town of the start menu, without the menu, so
## without words. Each source pixel is three wide, as in the game.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_front.gd -- docs/assets/page/town.png

const EveningTown := preload("res://src/ui/start/evening_town.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.shaking_and_flashes = false  # Always the same moment, one with many fireflies.
	root.add_child(EveningTown.new())
	for _frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	quit(picture.save_png(OS.get_cmdline_user_args()[0]))
