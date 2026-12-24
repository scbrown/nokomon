extends SceneTree
## The farms west of Brassleaf in the running game, as the player sees them at 1280 x
## 720, and the whole sample in both states:
##
##     godot --path . --script res://tests/tools/capture_farmland.gd -- FOLDER [name ...]
##
## With names after the folder, only these pictures.

const VIEW := Vector2i(1280, 720)
## Where the player stands, whether the field is sown and the embankment open.
const SHOTS := {
	"path-closed": [Vector2(1452, 1470), true, false],
	"path-open": [Vector2(1440, 1450), false, true],
	"under-the-line": [Vector2(1440, 1330), false, true],
	"field-sown": [Vector2(1452, 1580), true, false],
	"field-left": [Vector2(1452, 1840), false, true],
	"farmstead": [Vector2(2640, 780), true, false],
	"windmill": [Vector2(620, 860), true, false],
	"orchard": [Vector2(690, 1930), true, false],
	"towards-brassleaf": [Vector2(3300, 900), true, false],
	"towards-fernwood": [Vector2(3000, 1890), true, false],
}
const MAPS := {"map-closed": [true, false], "map-open": [false, true]}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	var sample: FarmSample = load("res://tests/farmland/farm_sample.tscn").instantiate()
	root.add_child(sample)
	sample.player.input_enabled = false
	for shot: String in SHOTS:
		if words.size() > 1 and shot not in words:
			continue
		root.size = VIEW
		sample.show_state(SHOTS[shot][1], SHOTS[shot][2])
		sample.player.position = SHOTS[shot][0]
		sample.player.face("up" if shot == "under-the-line" else "down")
		await _save(words[0].path_join(shot + ".png"))
	# One source pixel to a pixel; the size of the world would be three times that.
	var whole := FarmSample.TILES * 32
	for map: String in MAPS:
		if words.size() > 1 and map not in words:
			continue
		sample.show_state(MAPS[map][0], MAPS[map][1])
		sample.player.position = FarmSample.PLAYER_START
		sample.camera.enabled = false
		sample.camera.set_process(false)
		root.size = whole
		root.content_scale_size = whole
		root.canvas_transform = Transform2D(0.0, Vector2.ONE / FarmSample.PIXEL, 0.0, Vector2.ZERO)
		await _save(words[0].path_join(map + ".png"))
	sample.free()
	quit()


func _save(path: String) -> void:
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
