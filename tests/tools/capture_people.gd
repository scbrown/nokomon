extends SceneTree
## Capture the people of Brassleaf in the running world, beside the player:
## godot --path . --script tests/tools/capture_people.gd -- /tmp/town.png /tmp/close.png
## The first picture is the town at real size. The second is the same world four
## times closer, with every pose and the portraits.

const DIRECTIONS: Array[String] = ["down", "left", "up", "right"]
const TOWNSPEOPLE: Array[String] = ["doctor", "mill_keeper", "elder", "porter", "child"]

var world: ExplorationWorld


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 1088)
	root.content_scale_size = root.size
	world = ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var camera := root.get_camera_2d()
	camera.position_smoothing_enabled = false
	var args := OS.get_cmdline_user_args()

	var town: Array[Node] = [
		_person("corin", "idle_left", Vector2(1090, 520)),
		_person("doctor", "idle_down", Vector2(634, 808)),
		_person("elder", "idle_left", Vector2(690, 905)),
		_person("mill_keeper", "idle_down", Vector2(775, 330)),
		_person("porter", "idle_up", Vector2(560, 590)),
		_person("child", "idle_right", Vector2(664, 908)),
	]
	world.place_player(Vector2(1040, 520))
	camera.global_position = Vector2(640, 544)
	var result := await _save(args[0])
	for node in town:
		node.free()

	# Close view: 320 x 272 world pixels around the path out of town.
	camera.zoom = Vector2.ONE * 4
	world.place_player(Vector2(824, 505))
	camera.global_position = Vector2(960, 560)
	for column in 4:
		_person("corin", "idle_" + DIRECTIONS[column], Vector2(864 + column * 30, 505))
		for step in 2:
			var walker := _person("corin", "walk_" + DIRECTIONS[column], Vector2(824 + (column * 2 + step) * 30, 535))
			walker.pause()
			walker.frame = 1 + step * 2
		for index in TOWNSPEOPLE.size():
			var cell := Vector2(824 + (column + (index % 2) * 4.5) * 30, 565 + (index / 2) * 30)
			_person(TOWNSPEOPLE[index], "idle_" + DIRECTIONS[column], cell)
	var mossling := world.creature_named("Mossling")
	mossling.position = Vector2(1092, 540)
	var portraits: Array[String] = ["corin", "doctor", "mill_keeper"]
	for index in portraits.size():
		var portrait := Sprite2D.new()
		portrait.texture = load("res://assets/gen/%s_portrait.png" % portraits[index])
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.position = Vector2(960 + index * 52, 660)
		portrait.z_index = 5
		world.add_child(portrait)
	var second := await _save(args[1])
	quit(result if result != OK else second)


func _person(id: String, animation: String, at: Vector2) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/people/%s_frames.tres" % id)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = at
	sprite.z_index = 4
	world.add_child(sprite)
	sprite.play(animation)
	return sprite


func _save(path: String) -> int:
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)
