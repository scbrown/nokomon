extends SceneTree
## Lay out the clinic from the inside, with the sanctuary paddock behind it, in the
## running game at the world's one pixel size:
##
##     godot --path . --script res://tests/tools/capture_clinic_inside.gd -- room.png
##
## The layout is only an example. Tile columns and rows are explained in
## art/pxl/world/clinic.pxl.

const PIXEL := ExplorationWorld.PIXEL
const TILE := 32
const VIEW := Vector2i(1280, 1088)
const ORIGIN := Vector2(64, 16)
const COLUMNS := 12
## Row of the upper half of the back wall; the paddock lies above, the floor below.
const WALL := 4
const FLOOR_ROWS := 4
const LAST := COLUMNS - 1
const WINDOW := 5
const DOOR := 5

const FLOOR := Vector2i(0, 0)
const FLOOR_WORN := Vector2i(1, 0)
const FLOOR_SHADE := Vector2i(2, 0)
const FLOOR_SUN := Vector2i(3, 0)
const FLOOR_MAT := Vector2i(5, 0)
const BACK_WALL := Vector2i(0, 1)
const SIDE_WALL := Vector2i(4, 1)
const FRONT_WALL := Vector2i(6, 1)
const FRONT_DOOR := Vector2i(7, 1)
const FRONT_CORNER := Vector2i(4, 2)
const GRASS := Vector2i(0, 3)
const TRODDEN := Vector2i(3, 3)
const TRODDEN_TOP := Vector2i(4, 3)
const FENCE := Vector2i(0, 4)
const FENCE_SIDE := Vector2i(1, 4)
const FENCE_CORNER := Vector2i(3, 4)
const FENCE_GATE := Vector2i(7, 4)

## Everything that stands: name, middle of its lower edge in source pixels.
const STANDING := [
	["clinic_door_back", Vector2(304, 192)],
	["clinic_cabinet", Vector2(242, 196)], ["clinic_stove_0", Vector2(336, 208)],
	["clinic_plant_fern", Vector2(126, 204)], ["clinic_bed", Vector2(50, 228)], ["clinic_bed_open", Vector2(90, 228)],
	["clinic_desk", Vector2(272, 268)], ["clinic_plant_aloe", Vector2(334, 314)],
	["sanctuary_shelter", Vector2(72, 94)], ["sanctuary_trough", Vector2(140, 68)],
	["sanctuary_straw", Vector2(206, 104)], ["sanctuary_tree", Vector2(286, 100)],
	["mossling_idle_0", Vector2(66, 301)], ["cindervole_idle_0", Vector2(130, 306)], ["mirewarden_idle_0", Vector2(236, 312)],
	["brackenewt_idle_0", Vector2(176, 92)], ["gloamoth_idle_0", Vector2(232, 60)], ["mossling_idle_1", Vector2(120, 120)],
	["kilnvole_idle_0", Vector2(336, 118)],
]

var world: ExplorationWorld
## Drawn first: ground, walls and what lies flat or hangs.
var ground := Node2D.new()


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = VIEW
	root.content_scale_size = VIEW
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(main)
	await process_frame
	world = main.world
	world.set_player_input_enabled(false)
	main.get_node("Interface/Hud").hide()
	for child in world.get_children():
		if child is CanvasItem and child != world.player:
			child.hide()
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.add_child(ground)
	var night := ColorRect.new()
	night.color = Color("#172422")
	night.size = VIEW
	ground.add_child(night)

	_build_paddock()
	_build_room()
	_hang("clinic_window", Vector2(WINDOW * TILE, WALL * TILE + 22))
	_hang("clinic_herbs", Vector2(4 * TILE, WALL * TILE + 22))
	_hang("clinic_rug", Vector2(132, 236))
	_hang("clinic_nest", Vector2(42, 278))
	_hang("clinic_nest", Vector2(106, 283))
	for thing: Array in STANDING:
		_stand(load("res://assets/gen/%s.png" % thing[0]), thing[1])
	var doctor := AtlasTexture.new()
	doctor.atlas = load("res://assets/gen/doctor_sheet.png")
	doctor.region = Rect2(0, 0, 24, 24)
	_stand(doctor, Vector2(236, 262))
	world.player.position = ORIGIN + Vector2(176, 262) * PIXEL

	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	camera.top_level = true
	camera.position = VIEW / 2
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]))


func _build_paddock() -> void:
	for x in COLUMNS:
		for y in WALL + 1:
			var kind: Vector2i = GRASS + Vector2i([0, 0, 0, 1, 0, 2][(x * 5 + y * 7) % 6], 0)
			_tile(TRODDEN if y == WALL else (TRODDEN_TOP if y == WALL - 1 else kind), x, y)
		var fence := FENCE
		if x == 0 or x == LAST:
			fence = FENCE_CORNER + Vector2i(mini(x, 1), 0)
		elif x == DOOR:
			fence = FENCE_GATE
		_tile(fence, x, 0)
	for y in range(1, WALL):
		_tile(FENCE_SIDE, 0, y)
		_tile(FENCE_SIDE + Vector2i(1, 0), LAST, y)


func _build_room() -> void:
	for x in COLUMNS:
		# Left end, plain wall, a post, right end.
		var part := 0 if x == 0 else (3 if x == LAST else (2 if x == 3 or x == 8 else 1))
		_tile(BACK_WALL + Vector2i(part, 0), x, WALL)
		_tile(BACK_WALL + Vector2i(part, 1), x, WALL + 1)
	var first := WALL + 2
	var end := first + FLOOR_ROWS
	for y in range(first, end):
		for x in range(1, LAST):
			var kind := FLOOR_WORN if (x * 3 + y * 5) % 7 == 0 else FLOOR
			if y == first:
				kind = FLOOR_SUN + Vector2i(x - WINDOW, 0) if x == WINDOW or x == WINDOW + 1 else FLOOR_SHADE
			elif y == end - 1 and x == DOOR:
				kind = FLOOR_MAT
			_tile(kind, x, y)
		_tile(SIDE_WALL, 0, y)
		_tile(SIDE_WALL + Vector2i(1, 0), LAST, y)
	for x in range(1, LAST):
		_tile(FRONT_DOOR if x == DOOR else FRONT_WALL, x, end)
	_tile(FRONT_CORNER, 0, end)
	_tile(FRONT_CORNER + Vector2i(1, 0), LAST, end)


func _tile(kind: Vector2i, x: int, y: int) -> void:
	var part := AtlasTexture.new()
	part.atlas = load("res://assets/gen/clinic_tiles.png")
	part.region = Rect2(kind * TILE, Vector2(TILE, TILE))
	_flat(part, Vector2(x, y) * TILE)


func _hang(asset: String, corner: Vector2) -> void:
	_flat(load("res://assets/gen/%s.png" % asset), corner)


func _flat(texture: Texture2D, corner: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = ORIGIN + corner * PIXEL
	sprite.scale = Vector2.ONE * PIXEL
	ground.add_child(sprite)


## The world sorts by position, so a sprite stands on its lower edge.
func _stand(texture: Texture2D, foot: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -Vector2(texture.get_width() / 2, texture.get_height())
	sprite.position = ORIGIN + foot * PIXEL
	sprite.scale = Vector2.ONE * PIXEL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.add_child(sprite)
