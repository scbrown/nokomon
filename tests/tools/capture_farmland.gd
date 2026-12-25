extends SceneTree
## The farms west of Brassleaf in the running game, as the player sees them at 1280 x
## 720, and the whole sample in both states:
##
##     godot --path . --script res://tests/tools/capture_farmland.gd -- FOLDER [name ...]
##
## With names after the folder, only these pictures.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const VIEW := Vector2i(1280, 720)
## Where the player stands, whether the field is sown and the embankment open.
const SHOTS := {
	"path-closed": [Vector2(1452, 1470), true, false],
	"path-open": [Vector2(1440, 1450), false, true],
	"under-the-line": [Vector2(1440, 1330), false, true],
	"field-sown": [Vector2(1452, 1580), true, false],
	"field-left": [Vector2(1452, 1840), false, true],
	"farmstead": [Vector2(2580, 702), true, false],
	"windmill": [Vector2(450, 678), true, false],
	"orchard": [Vector2(744, 1983), true, false],
	"towards-brassleaf": [Vector2(3300, 900), true, false],
	"towards-fernwood": [Vector2(3000, 1890), true, false],
}
## The places beside it, as they are in the game.
const NEIGHBORS := {"brassleaf": Vector2(540, 540), "fernwood": Vector2(1500, 480)}
const MAPS := {"map-closed": [true, false], "map-open": [false, true]}


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var words := DrawSeldom.words()
	var sample: FarmSample = load("res://tests/farmland/farm_sample.tscn").instantiate()
	root.add_child(sample)
	sample.player.input_enabled = false
	for shot: String in SHOTS:
		if not DrawSeldom.wants(shot) or words.size() > 1 and shot not in words:
			continue
		root.size = VIEW
		sample.show_state(SHOTS[shot][1], SHOTS[shot][2])
		sample.player.position = SHOTS[shot][0]
		sample.player.face("up" if shot == "under-the-line" else "down")
		await _save(words[0].path_join(shot + ".png"))
		if shot == "windmill":
			await _save_sails(sample.scenery.get_node("Windmill"), words[0])
	# One source pixel to a pixel; the size of the world would be three times that.
	var whole := FarmSample.TILES * 32
	for map: String in MAPS:
		if not DrawSeldom.wants(map) or words.size() > 1 and map not in words:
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
	for place: String in NEIGHBORS:
		if not DrawSeldom.wants(place) or words.size() > 1 and place not in words:
			continue
		root.size = VIEW
		root.content_scale_size = VIEW
		var world := ExplorationWorld.new()
		root.add_child(world)
		world.set_player_input_enabled(false)
		world.player.position = NEIGHBORS[place]
		root.get_camera_2d().position_smoothing_enabled = false
		await _save(words[0].path_join(place + ".png"))
		world.free()
	quit()


## Every picture of the turning sails, for a GIF.
func _save_sails(mill: AnimatedSprite2D, folder: String) -> void:
	mill.pause()
	for frame in FarmScenery.WINDMILL_FRAMES:
		mill.frame = frame
		await _save(folder.path_join("windmill-%d.png" % frame))


func _save(path: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, path)
