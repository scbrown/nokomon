extends SceneTree
## Place the water and mill set in the running game, in every state:
## godot --path . --script tests/tools/capture_water.gd -- both_states.png start.png wheel.png
##
## both_states.png  left: the water goes to the town; right: it goes to the pool
## start.png        the pool low and choked, with its three snags
## wheel.png        the three wheel frames and the standing mill

const TOWN_VIEW := Rect2i(300, 60, 620, 380)
const POOL_VIEW := Rect2i(1400, 540, 460, 280)
const SLUICE_VIEW := Rect2i(1080, 800, 460, 240)
const MILL := Vector2(692, 72)
const POOL := Vector2(1564, 596)
const POOL_TILES := Vector2i(6, 5)
const COTTAGES: Array[Vector2] = [Vector2(80, 88), Vector2(396, 88), Vector2(160, 588)]
const GAP := 12

var main: Main
var world: ExplorationWorld
var placed: Array[Node] = []


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	world = main.world
	world.set_player_input_enabled(false)
	main.get_node("Interface/Hud").hide()
	root.get_camera_2d().position_smoothing_enabled = false
	var args := OS.get_cmdline_user_args()

	var columns: Array[Image] = []
	for goes_to: String in ["town", "pool"]:
		_clear()
		_place_town(goes_to == "town", 0)
		_place_pool("pool_full" if goes_to == "pool" else "pool_dry", "reeds_green" if goes_to == "pool" else "reeds_dry")
		_place("sluice_" + goes_to, Vector2(1240, 850), 4)
		columns.append(_stack([
			await _shoot(TOWN_VIEW, Vector2(650, 400)),
			await _shoot(POOL_VIEW, Vector2(1520, 700)),
			await _shoot(SLUICE_VIEW, Vector2(1200, 1000)),
		], true))
	var result := _stack(columns, false).save_png(args[0])

	_clear()
	_place_town(false, 0)
	_place_pool("pool_low", "reeds_choked")
	for spot: Vector2 in [Vector2(114, 34), Vector2(26, 34), Vector2(88, 74)]:
		_place("pool_scum", POOL + spot, 1)
	_place("snag_log", POOL + Vector2(20, 92), 1)
	_place("snag_stump", POOL + Vector2(124, 82), 1)
	_place("snag_brush", POOL + Vector2(76, 116), 1)
	result = maxi(result, (await _shoot(POOL_VIEW, Vector2(1520, 700))).save_png(args[1]))

	var frames: Array[Image] = []
	for frame in 4:
		_clear()
		_place_town(frame < 3, frame)
		frames.append(await _shoot(Rect2i(680, 60, 190, 290), Vector2(740, 345)))
	result = maxi(result, _stack(frames, false).save_png(args[2]))
	quit(result)


func _place_town(watered: bool, frame: int) -> void:
	_place("mill_turning_%d" % frame if watered else "mill_standing", MILL, 4)
	var beds := ["cabbage", "beans", "squash", "cabbage"]
	for row in 2:
		for column in 4:
			var bed: String = beds[(column + row * 2) % 4]
			_place("garden_%s_%s" % [bed, "green" if watered else "brown"], Vector2(732 + column * 32, 268 + row * 32), 1)
	if not watered:
		for cottage in COTTAGES:
			for window: Vector2 in [Vector2(10, 29), Vector2(47, 29)]:
				_place("window_shuttered", cottage + window * 4, 4)


## Lay the 3 x 3 sheet out as a larger pool: corners once, edges and middle repeated.
func _place_pool(sheet: String, reeds: String) -> void:
	for y in POOL_TILES.y:
		for x in POOL_TILES.x:
			var tile := Vector2i(
				0 if x == 0 else (2 if x == POOL_TILES.x - 1 else 1), 0 if y == 0 else (2 if y == POOL_TILES.y - 1 else 1)
			)
			var atlas := AtlasTexture.new()
			atlas.atlas = load("res://assets/gen/%s.png" % sheet)
			atlas.region = Rect2(tile * 32, Vector2(32, 32))
			_add(atlas, POOL + Vector2(x, y) * 32, 1)
	for spot: Vector2 in [Vector2(8, 8), Vector2(30, 0), Vector2(150, 14), Vector2(4, 58), Vector2(160, 104), Vector2(138, 118)]:
		_place(reeds, POOL + spot, 1)


func _place(asset: String, origin: Vector2, pixel_scale: int) -> void:
	_add(load("res://assets/gen/%s.png" % asset), origin, pixel_scale)


func _add(texture: Texture2D, origin: Vector2, pixel_scale: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = origin
	sprite.scale = Vector2.ONE * pixel_scale
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.add_child(sprite)
	# Behind the creatures and the player, in the order placed.
	world.move_child(sprite, world.player.get_index())
	placed.append(sprite)


func _clear() -> void:
	for node in placed:
		node.free()
	placed.clear()


## Real-size picture of one part of the world, with the player standing in it.
func _shoot(view: Rect2i, player_at: Vector2) -> Image:
	world.player.position = player_at
	var camera: Camera2D = root.get_camera_2d()
	camera.top_level = true
	camera.position = Vector2(view.get_center())
	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var corner := Vector2i((world.get_global_transform_with_canvas() * Vector2(view.position)).round())
	return image.get_region(Rect2i(corner, view.size))


func _stack(parts: Array[Image], down: bool) -> Image:
	var size := Vector2i.ZERO
	for part in parts:
		if down:
			size = Vector2i(maxi(size.x, part.get_width()), size.y + part.get_height() + GAP)
		else:
			size = Vector2i(size.x + part.get_width() + GAP, maxi(size.y, part.get_height()))
	size -= Vector2i(0, GAP) if down else Vector2i(GAP, 0)
	var sheet := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#172422"))
	var at := Vector2i.ZERO
	for part in parts:
		part.convert(Image.FORMAT_RGBA8)
		var middle := Vector2i((size.x - part.get_width()) / 2, 0) if down else Vector2i.ZERO
		sheet.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), at + middle)
		at += Vector2i(0, part.get_height() + GAP) if down else Vector2i(part.get_width() + GAP, 0)
	return sheet
