extends SceneTree
## The scenery of town and forest: ground without holes or hard lines, one pixel
## size for everything, solid buildings, and free places for whoever lives here.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const PIXEL := ExplorationWorld.PIXEL
const PLAYER_HEIGHT := 24 * PIXEL
const FLOOR_FILE := "res://assets/gen/fernwood_floor.png"
## Where the edges of the hollows are in some rows of the picture, in world units: in, out
## and so on, as they were from the start. They may be off by less than EDGE.
const HOLLOWS: Dictionary[int, Array] = {
	48: [7, 86, 221, 332], 72: [4, 89, 207, 335], 120: [211, 314], 168: [86, 229],
	216: [54, 239], 264: [75, 239], 312: [100, 229], 360: [143, 221],
	408: [161, 204], 456: [150, 193], 480: [147, 189],
}
const EDGE := 9
## The hollows and all that lies in them are darker, moss and grass are lighter.
const HOLLOW_LIGHT := 0.33
const HOUSES: Array[String] = ["house_red_lit", "house_ochre_lit", "clinic"]
const SOLID: Array[String] = ["house_", "clinic", "tree_", "fence", "crate"]

var failures := 0
var world: ExplorationWorld
var scenery: WorldScenery


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	world = ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var dialogue := DialogueBox.new()
	root.add_child(dialogue)
	var session := GameSession.new()
	# No opening scene.
	session.world_state.set_fact(&"familiar_name", "Wick")
	world.add_features(session, dialogue)
	scenery = world.get_node("Scenery")
	_check_ground()
	_check_floor_picture()
	_check_pixel_size(world)
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		session.world_state.set_fact(WaterDecision.FACT, goes_to)
		await process_frame
		_check_pixel_size(world)
	_check_solid()
	_check_clearings()
	world.free()
	dialogue.free()
	if failures == 0:
		print("World scenery tests passed.")
	quit(1 if failures else 0)


## Every tile knows its four corners, and neighbors share theirs, so two kinds of
## ground meet only inside a tile that draws a soft edge between them.
func _check_ground() -> void:
	var layer: TileMapLayer = scenery.get_node("Terrain")
	var width := ExplorationWorld.HOLLOW_X / WorldScenery.TILE
	var height := ceili(float(ExplorationWorld.WORLD_SIZE.y) / WorldScenery.TILE)
	_expect(layer.get_used_cells().size() == width * height, "ground up to the Hollow and the edges of the world")
	var found := {}
	for y in height:
		for x in width:
			var data := layer.get_cell_tile_data(Vector2i(x, y))
			var corners := ""
			for corner: TileSet.CellNeighbor in [
				TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
				TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
			]:
				corners += "EFP"[data.get_terrain_peering_bit(corner)] if data != null else "?"
			var wanted := SceneryLayout.GROUND[y].substr(x, 2) + SceneryLayout.GROUND[y + 1].substr(x, 2)
			_expect(corners == wanted, "tile %d, %d: %s, not %s" % [x, y, corners, wanted])
			found[corners] = true
	for kind: String in ["E", "F", "P"]:
		_expect(found.has(kind.repeat(4)), "some ground is all %s" % kind)
	_expect(_path_reaches(Vector2i(4, 5), Vector2i(20, 5)), "a path leads from the town to the Hollow entrance")
	_expect(_path_reaches(Vector2i(4, 5), Vector2i(16, 9)), "and to the pool")


func _path_reaches(from: Vector2i, to: Vector2i) -> bool:
	var seen := {from: true}
	var next: Array[Vector2i] = [from]
	while not next.is_empty():
		var at: Vector2i = next.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var cell := at + step
			if cell.y < 0 or cell.y >= SceneryLayout.GROUND.size() or cell.x < 0 or cell.x >= SceneryLayout.GROUND[cell.y].length():
				continue
			if SceneryLayout.GROUND[cell.y][cell.x] == "P" and not seen.has(cell):
				seen[cell] = true
				next.append(cell)
	return seen.has(to)


func _check_floor_picture() -> void:
	var sprite: Sprite2D = scenery.get_node("FernwoodFloor")
	_expect(sprite.texture.resource_path == FLOOR_FILE and sprite.is_visible_in_tree(), "the forest floor is in the world")
	_expect(sprite.modulate == Color.WHITE and not sprite.region_enabled, "as it was drawn, and all of it")
	var picture := sprite.texture.get_image()
	var room := Vector2(picture.get_size() * PIXEL) - WorldScenery.FLOOR_SIZE
	_expect(picture.get_used_rect().size == picture.get_size() and room.x >= 0 and room.x < PIXEL and room.y == 0, "it fills its room")
	_check_hollows(picture)
	# Plants on every stretch of its border that the pool does not cover.
	var area := Rect2(sprite.position, WorldScenery.FLOOR_SIZE)
	var bare := 0
	for along in range(0, int(2 * (area.size.x + area.size.y)), 6):
		var point := WorldScenery._point_on_edge(area, along)
		if SceneryLayout.POOL.has_point(point):
			continue
		var covered := scenery.get_children().any(func(node: Node) -> bool:
			var plant := node as Sprite2D
			return plant != null and plant != sprite and plant.z_index == 0 and (plant.transform * plant.get_rect()).grow(3).has_point(point)
		)
		bare += int(not covered)
	_expect(bare == 0, "no bare border: %d of its points" % bare)


## The dark places keep their outline, because creatures, walks and tracks go by it, and
## nothing in them is so light that whoever stands there is lost.
func _check_hollows(picture: Image) -> void:
	for y: int in HOLLOWS:
		var edges: Array = HOLLOWS[y]
		for index in edges.size():
			var inward := 1 if index % 2 == 0 else -1
			var within := picture.get_pixel((edges[index] + inward * EDGE) / PIXEL, y / PIXEL)
			_expect(within.get_luminance() < HOLLOW_LIGHT, "%d, %d is in the hollow" % [edges[index] + inward * EDGE, y])
			var outside: int = edges[index] - inward * EDGE
			if outside >= 0:  # The small hollow almost touches the border.
				_expect(picture.get_pixel(outside / PIXEL, y / PIXEL).get_luminance() > HOLLOW_LIGHT, "%d, %d is on the moss" % [outside, y])
	var spawn := ContentCatalog.spawn(&"srmimilghel")
	var feet := Vector2i((spawn.position + Vector2(0, VisibleCreature.GROUND) - SceneryLayout.FLOOR) / PIXEL)
	for x in range(-12, 13):
		for y in range(-24, 3):
			_expect(picture.get_pixel(feet.x + x, feet.y + y).get_luminance() < HOLLOW_LIGHT, "it is dark behind Srmimilghel at %d, %d" % [x, y])


## Every picture in the world has the world's pixel size, now and in every state
## of the water.
func _check_pixel_size(parent: Node) -> void:
	for node in parent.find_children("*", "", true, false):
		if node.is_queued_for_deletion():
			continue
		if node is Sprite2D or node is AnimatedSprite2D or node is TileMapLayer:
			var item := node as Node2D
			var size := item.global_transform.get_scale()
			_expect(size.is_equal_approx(Vector2.ONE * PIXEL), "%s is drawn at %s" % [node.get_path(), size])
			_expect(_is_nearest(item), "%s has crisp pixels" % node.get_path())
		if node is Sprite2D:
			_expect(not node.texture is AtlasTexture or node.texture.atlas.resource_path.begins_with("res://assets/gen/"), "%s is not borrowed" % node.get_path())
			_expect(not node.texture.resource_path.contains("/vendor/"), "%s is not borrowed" % node.get_path())
		if node is Sprite2D and node.get_parent() == scenery:
			_expect(node.position == node.position.snappedf(PIXEL), "%s stands on the pixel grid: %s" % [node.name, node.position])


func _is_nearest(item: CanvasItem) -> bool:
	while item.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE and item.get_parent() is CanvasItem:
		item = item.get_parent()
	return item.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST


func _check_solid() -> void:
	for thing in SceneryLayout.things():
		var feet := Vector2(thing[1], thing[2])
		if SOLID.any(func(start: String) -> bool: return thing[0].begins_with(start)) and world._inside_world(feet) == feet:
			_expect(world._is_blocked(feet - Vector2(0, PIXEL)), "%s at %s is solid" % [thing[0], feet])
			_expect(not WorldScenery.base_of(thing[0], feet).has_point(feet + Vector2(0, 2 * PIXEL)), "only at its base")
	# Whoever goes behind a house looks out over its roof.
	for house in HOUSES:
		var size := WorldScenery.picture(house).get_size() * PIXEL
		var base := WorldScenery.base_of(house, Vector2.ZERO)
		var player_top := base.position.y - PLAYER_HEIGHT
		_expect(player_top < -size.y and base.position.y > -size.y, "behind the %s the player is partly hidden" % house)
	_expect(scenery.y_sort_enabled and world.y_sort_enabled, "whoever stands further down is in front")
	# World features draw the mill keeper's house and the mill.
	for place: Vector2 in [Vector2(540, 300), Vector2(777, 280)]:
		_expect(world._is_blocked(place), "something solid is at %s" % place)


func _check_clearings() -> void:
	for spawn in ContentCatalog.spawns():
		if not spawn.roams:
			continue
		for y in range(int(spawn.home.position.y), int(spawn.home.end.y) + 1, 5):
			for x in range(int(spawn.home.position.x), int(spawn.home.end.x) + 1, 5):
				if scenery.blocks(Vector2(x, y)):
					_expect(false, "%s has something solid in its home at %d, %d" % [spawn.id, x, y])
					return
		var body := Rect2(spawn.position - Vector2(48, 60), Vector2(96, 96))
		for thing in SceneryLayout.things():
			if thing[0].begins_with("tree_") and thing[2] > spawn.position.y:
				var size := WorldScenery.picture(thing[0]).get_size() * PIXEL
				var tree := Rect2(Vector2(thing[1] - size.x / 2, thing[2] - size.y), size)
				_expect(not tree.intersects(body), "the %s at %d, %d hides the place of %s" % [thing[0], thing[1], thing[2], spawn.id])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
