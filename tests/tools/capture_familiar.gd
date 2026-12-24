extends SceneTree
## Capture the familiar in the running game, beside the player and the creatures.
## The first picture is the game at real size, the second the set at 4x:
## godot --path . --script tests/tools/capture_familiar.gd -- /tmp/world.png /tmp/close.png

const LOOKS := [
	preload("res://assets/gen/familiar/familiar_frames.tres"),
	preload("res://assets/gen/familiar/familiar_glow_frames.tres"),
]
const PORTRAITS := [
	preload("res://assets/gen/familiar_portrait.png"),
	preload("res://assets/gen/familiar_portrait_glow.png"),
]
## Each pose shown: animation and frame.
const POSES := [["idle", 0], ["walk", 1], ["walk", 3], ["rest", 0]]
const PLAYER := Vector2(1100, 465)
## The part of the world in the second picture, clear of the fence and in sight of Mossling.
const CLOSE := Rect2i(950, 390, 320, 240)


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	world.place_player(PLAYER)
	for look in 2:
		var origin := Vector2(CLOSE.position) + Vector2(16 + look * 160, 128)
		_add_sprite(world, PORTRAITS[look], origin + Vector2(112, 14))
		for row in 4:
			var direction: String = ["down", "up", "left", "right"][row]
			for column in POSES.size():
				var frames: SpriteFrames = LOOKS[look]
				var texture := frames.get_frame_texture(POSES[column][0] + "_" + direction, POSES[column][1])
				_add_sprite(world, texture, origin + Vector2(column * 27, row * 28))
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	var result := picture.save_png(args[0])
	var corner := Vector2i(PLAYER) - picture.get_size() / 2
	var close := picture.get_region(Rect2i(CLOSE.position - corner, CLOSE.size))
	close.resize(CLOSE.size.x * 4, CLOSE.size.y * 4, Image.INTERPOLATE_NEAREST)
	quit(result if result != OK else close.save_png(args[1]))


func _add_sprite(world: Node2D, texture: Texture2D, center: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = center
	sprite.z_index = 2
	world.add_child(sprite)
