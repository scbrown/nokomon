extends SceneTree
## Place the water and mill set in the running game, in every state:
## godot --path . --script tests/tools/capture_water.gd -- both_states.png start.png wheel.png
##
## both_states.png  left: the water goes to the town; right: it goes to the pool
## start.png        the pool low and choked, with its three snags
## wheel.png        the three wheel frames and the standing mill
##
## Everything here is drawn at the world's one pixel size. The ground is not yet,
## so this tool lays it out again at that size, and hides the borrowed atlas
## scenery. The cottages keep their ground area, so they stay as they are.

const PIXEL := ExplorationWorld.PIXEL
const TOWN_VIEW := Rect2i(380, 60, 560, 400)
const POOL_VIEW := Rect2i(1390, 510, 520, 340)
const SLUICE_VIEW := Rect2i(1980, 400, 480, 220)
const MILL := Vector2(693, 81)
const GARDEN := Vector2(672, 345)
const POOL := Vector2(1518, 537)
const SLUICE := Vector2(2148, 450)
const POOL_TILES := Vector2i(3, 3)
const COTTAGES: Array[Vector2] = [Vector2(80, 88), Vector2(396, 88), Vector2(160, 588)]
const GAP := 12

var main: Main
var world: ExplorationWorld
var placed: Array[Node] = []
## Pool and garden lie here: above the painted clearing, behind all that stands.
var ground := Node2D.new()


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	world = main.world
	world.set_player_input_enabled(false)
	main.get_node("Interface/Hud").hide()
	_lay_ground()
	world.add_child(ground)
	root.get_camera_2d().position_smoothing_enabled = false
	var args := OS.get_cmdline_user_args()

	var columns: Array[Image] = []
	for goes_to: String in ["town", "pool"]:
		_clear()
		_place_town(goes_to == "town", 0)
		_place_pool("pool_full" if goes_to == "pool" else "pool_dry", "reeds_green" if goes_to == "pool" else "reeds_dry")
		_place("sluice_" + goes_to, SLUICE)
		columns.append(_stack([
			await _shoot(TOWN_VIEW, Vector2(630, 424)),
			await _shoot(POOL_VIEW, Vector2(1857, 726)),
			await _shoot(SLUICE_VIEW, Vector2(2090, 574)),
		], true))
	var result := _stack(columns, false).save_png(args[0])

	_clear()
	_place_town(false, 0)
	_place_pool("pool_low", "reeds_choked")
	_place("pool_scum", POOL + Vector2(150, 66), true)
	_place("pool_scum", POOL + Vector2(60, 108), true)
	_place("snag_log", POOL + Vector2(36, 174))
	_place("snag_stump", POOL + Vector2(177, 111))
	_place("snag_brush", POOL + Vector2(135, 195))
	result = maxi(result, (await _shoot(POOL_VIEW, Vector2(1857, 726))).save_png(args[1]))

	var frames: Array[Image] = []
	for frame in 4:
		_clear()
		_place_town(frame < 3, frame)
		frames.append(await _shoot(Rect2i(660, 66, 216, 390), Vector2(740, 332)))
	result = maxi(result, _stack(frames, false).save_png(args[2]))
	quit(result)


func _lay_ground() -> void:
	var terrain := world.get_node("Terrain") as TileMapLayer
	terrain.scale = Vector2.ONE * PIXEL
	var tile := ExplorationWorld.GRID_SIZE * PIXEL
	terrain.clear()
	for y in range(ceili(1088.0 / tile)):
		for x in range(ExplorationWorld.HOLLOW_X / tile):
			var ground := 2 if x < 9 else int((x * 7 + y * 11) % 9 < 3)
			terrain.set_cell(Vector2i(x, y), 0, Vector2i(ground, 0))
	world.get_node("FernwoodShrubs").hide()
	for child in world.get_children():
		if child is Sprite2D and child.texture is AtlasTexture or child is Polygon2D:
			child.hide()


func _place_town(watered: bool, frame: int) -> void:
	_place("mill_turning_%d" % frame if watered else "mill_standing", MILL)
	var state := "green" if watered else "brown"
	_place("garden_cabbage_" + state, GARDEN, true)
	_place("garden_%s_%s" % ["squash" if frame % 2 == 1 else "beans", state], GARDEN + Vector2(96, 0), true)
	if not watered:
		for cottage in COTTAGES:
			for window: Vector2 in [Vector2(10, 29), Vector2(47, 29)]:
				_place("window_shuttered", cottage + window * 4)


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
			_add(atlas, POOL + Vector2(x, y) * 32 * PIXEL, true)
	for spot: Vector2 in [Vector2(12, 3), Vector2(177, 6), Vector2(174, 150)]:
		_place(reeds, POOL + spot)


func _place(asset: String, origin: Vector2, flat := false) -> void:
	_add(load("res://assets/gen/%s.png" % asset), origin, flat)


func _add(texture: Texture2D, origin: Vector2, flat := false) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	# The world sorts by position, so a sprite stands on its lower edge.
	sprite.offset = Vector2(0, -texture.get_height())
	sprite.position = origin + Vector2(0, texture.get_height() * PIXEL)
	sprite.scale = Vector2.ONE * PIXEL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(ground if flat else world).add_child(sprite)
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
