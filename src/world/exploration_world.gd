class_name ExplorationWorld
extends Node2D

## Stable ID of this map in save data; it is not shown to the player.
const REGION_ID := &"brassleaf_fernwood"
const ATLAS: Texture2D = preload("res://assets/vendor/kenney_roguelike_rpg/atlas.png")
const FERNWOOD_TILESET: TileSet = preload("res://assets/gen/godot/fernwood_tileset.tres")
const FERNWOOD_FLOOR: Texture2D = preload("res://assets/world/fernwood_floor.png")
const SRMIMILGHEL_TEXTURE: Texture2D = preload("res://assets/creatures/srmimilghel/battle.png")
const MOSSLING_TEXTURE: Texture2D = preload("res://assets/gen/mossling_idle_0.png")
const CINDERVOLE_TEXTURE: Texture2D = preload("res://assets/gen/cindervole_idle_0.png")
const GLOAMOTH_TEXTURE: Texture2D = preload("res://assets/gen/gloamoth_idle_0.png")
const BRACKENEWT_TEXTURE: Texture2D = preload("res://assets/gen/brackenewt_idle_0.png")
const TOWN_HOUSE: Texture2D = preload("res://assets/gen/town_house.png")
const TOWN_CLINIC: Texture2D = preload("res://assets/gen/town_clinic.png")
const TOWN_RAIL: Texture2D = preload("res://assets/gen/town_rail.png")
const TOWN_FENCE: Texture2D = preload("res://assets/gen/town_fence.png")
const ATLAS_STEP := 17
const TILE_SIZE := 16
const GRID_SIZE := 32
## World units per source pixel, for everything drawn in the world.
const PIXEL := 3
const WORLD_SIZE := Vector2i(2880, 1088)
## The player's middle stays this far from the edge of the world.
const EDGE_MARGIN := 12.0
const WILD_LEVEL := 4
const FEATURES_FOLDER := "res://src/world/features/"
const CLINIC_DOOR := Vector2(634, 800)
## The Hollow is everything from here to the right. Fernwood ends here.
const HOLLOW_X := 1920
const HOLLOW_ENTRANCE_TOP := 400
const HOLLOW_ENTRANCE_BOTTOM := 620
const HOLLOW_GROUND := Color("#171c1f")
const HOLLOW_OUTLINE := Color("#46524c")
const FERNWOOD_SOURCE_REGION := Rect2(161, 61, 346, 495)
const FERNWOOD_FLOOR_RECT := Rect2(1216, 288, 352, 512)

var player: PlayerController
## Runs a battle for battle(), with the same arguments and result. Main sets it.
var battle_runner: Callable
var _camera: Camera2D
var _creatures: Array[VisibleCreature] = []
var _features: Array[WorldFeature] = []


func _ready() -> void:
	# Whoever stands further down is drawn in front.
	y_sort_enabled = true
	_build_terrain()
	_build_scenery()
	player = PlayerController.new()
	player.name = "Player"
	player.world = self
	player.position = Vector2(430, 500)
	player.add_to_group("player")
	add_child(player)
	_add_player_collision()

	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	player.add_child(_camera)

	_spawn_creature("Mossling", "curious", Vector2(1180, 430), Color("#6f9d55"), MOSSLING_TEXTURE)
	_spawn_creature("Cindervole", "wary", Vector2(1460, 720), Color("#b86537"), CINDERVOLE_TEXTURE)
	_spawn_creature("Gloamoth", "aggressive", Vector2(1670, 330), Color("#75638f"), GLOAMOTH_TEXTURE)
	_spawn_creature("Srmimilghel", "wary", Vector2(1376, 512), Color("#9a7448"), SRMIMILGHEL_TEXTURE)
	_spawn_creature("Brackenewt", "wary", Vector2(1650, 650), Color("#396858"), BRACKENEWT_TEXTURE)
	queue_redraw()


## Start everything in the features folder. Call this once, after loading.
func add_features(session: GameSession, dialogue: DialogueBox) -> void:
	# Unlike DirAccess, this also finds the scripts in an exported build.
	var file_names := ResourceLoader.list_directory(FEATURES_FOLDER)
	file_names.sort()
	for file_name in file_names:
		if not file_name.ends_with(".gd"):
			continue
		var feature: WorldFeature = load(FEATURES_FOLDER + file_name).new()
		feature.name = file_name.get_basename().to_pascal_case()
		feature.session = session
		feature.world = self
		feature.dialogue = dialogue
		_features.append(feature)
		add_child(feature)
	for feature in _features:
		feature.setup()


func try_interact() -> bool:
	for feature in _features:
		if feature.interact(player.position):
			return true
	for creature in _creatures:
		if creature.interact():
			return true
	return false


## Battle these creatures and wait for the end. Returns won, lost, withdrawn or
## befriended. After a loss the player already stands at the clinic.
func battle(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> StringName:
	return await battle_runner.call(opponents, kind)


## Battle the wild creature of that name. It wears what it wears in the world.
func start_encounter(creature_name: String) -> StringName:
	var found := creature_named(creature_name)
	var wild := CreatureInstance.new(ContentCatalog.creature(found.creature_id()), WILD_LEVEL)
	wild.cosmetics = found.cosmetics.duplicate()
	return await battle([wild], BattleState.Kind.WILD)


func set_player_input_enabled(enabled: bool) -> void:
	player.input_enabled = enabled


## Move the player at once, without the camera gliding after them.
func place_player(position_value: Vector2) -> void:
	player.position = _inside_world(position_value)
	_camera.reset_smoothing()


## Where a step really ends: inside the world, out of what features block, and
## sliding along it. A player who already stands in a blocked place may walk
## out, so that a feature can never lock them in.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	to = _inside_world(to)
	if not _is_blocked(to) or _is_blocked(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not _is_blocked(slide):
			return slide
	return from


func _inside_world(position_value: Vector2) -> Vector2:
	var margin := Vector2.ONE * EDGE_MARGIN
	return position_value.clamp(margin, Vector2(WORLD_SIZE) - margin)


func _is_blocked(position_value: Vector2) -> bool:
	return _features.any(func(feature: WorldFeature) -> bool: return feature.blocks(position_value))


func _spawn_creature(
	name_value: String,
	behavior_value: String,
	spawn_position: Vector2,
	color: Color,
	texture: Texture2D = null
) -> void:
	var creature := VisibleCreature.new()
	creature.creature_name = name_value
	creature.behavior = behavior_value
	creature.affinity_color = color
	creature.creature_texture = texture
	creature.position = spawn_position
	creature.approached.connect(start_encounter.unbind(1))
	add_child(creature)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 78.0
	shape.shape = circle
	creature.add_child(shape)
	_creatures.append(creature)


func _add_player_collision() -> void:
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20, 20)
	shape.shape = rectangle
	player.add_child(shape)


func _build_terrain() -> void:
	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = FERNWOOD_TILESET
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.z_index = -2
	add_child(terrain)
	for y in range(WORLD_SIZE.y / GRID_SIZE):
		for x in range(HOLLOW_X / GRID_SIZE):
			var tile := 0
			if x < 27:
				tile = 2
			elif (x * 7 + y * 11) % 9 < 3:
				tile = 1
			if x >= 24 and x < 36 and y >= 13 and y < 18:
				tile = 3
			terrain.set_cell(Vector2i(x, y), 0, Vector2i(tile, 0))

	var shrubs := TileMapLayer.new()
	shrubs.name = "FernwoodShrubs"
	shrubs.tile_set = FERNWOOD_TILESET
	shrubs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shrubs.z_index = 1
	add_child(shrubs)
	for cell: Vector2i in [
		Vector2i(30, 11), Vector2i(34, 9), Vector2i(41, 9),
		Vector2i(47, 9), Vector2i(54, 11), Vector2i(36, 25),
		Vector2i(43, 25), Vector2i(50, 24), Vector2i(56, 21),
	]:
		shrubs.set_cell(cell, 0, Vector2i(4, 0))


func _build_scenery() -> void:
	_build_town()
	# Vendor tiles are temporary scaffolding. Their placement establishes density,
	# layers, and scale while original Nokomon environment art is developed.
	for position_value: Vector2 in [
		Vector2(930, 210), Vector2(1080, 175), Vector2(1260, 190),
		Vector2(1450, 165), Vector2(1650, 205), Vector2(1840, 250),
		Vector2(1010, 870), Vector2(1210, 940), Vector2(1450, 915),
		Vector2(1690, 900), Vector2(1850, 790),
	]:
		_add_shadow(position_value + Vector2(0, 22), Vector2(48, 18))
		_add_atlas_tile(Vector2i(18, 10), position_value, 4.0, Color("#bdd28c"), 0)


	for position_value: Vector2 in [Vector2(885, 470), Vector2(935, 470), Vector2(985, 470), Vector2(1035, 470)]:
		_add_town_sprite(TOWN_FENCE, position_value - Vector2(24, 36), 3, 0)

	for position_value: Vector2 in [
		Vector2(125, 330), Vector2(360, 350), Vector2(705, 335),
		Vector2(115, 850), Vector2(455, 850), Vector2(740, 850),
	]:
		_add_atlas_tile(Vector2i(44, 22), position_value, 3.0, Color("#b77942"), 0)

	for position_value: Vector2 in [Vector2(465, 395), Vector2(700, 585), Vector2(790, 395)]:
		_add_atlas_tile(Vector2i(30, 8), position_value, 3.0, Color("#ffd16a"), 0)

	for position_value: Vector2 in [Vector2(540, 845), Vector2(600, 845), Vector2(660, 845)]:
		_add_atlas_tile(Vector2i(45, 13), position_value, 3.0, Color("#d8b27b"), 0)


func _build_town() -> void:
	# Buildings and rails share a four-world-pixel source pixel.
	for origin: Vector2 in [Vector2(80, 88), Vector2(396, 88), Vector2(160, 588)]:
		_add_town_sprite(TOWN_HOUSE, origin, 4, 0)
	_add_town_sprite(TOWN_CLINIC, Vector2(492, 568), 4, 0)
	for x in range(40, 808, 48):
		_add_town_sprite(TOWN_RAIL, Vector2(x, 465), 4, 0)


func _add_town_sprite(texture: Texture2D, origin: Vector2, pixel_scale: int, layer: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = origin
	sprite.scale = Vector2.ONE * pixel_scale
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = layer
	add_child(sprite)


func _add_atlas_tile(cell: Vector2i, position_value: Vector2, scale_value: float, tint: Color, z: int) -> void:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = Rect2(cell.x * ATLAS_STEP, cell.y * ATLAS_STEP, TILE_SIZE, TILE_SIZE)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = position_value
	sprite.scale = Vector2.ONE * scale_value
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = tint
	sprite.z_index = z
	add_child(sprite)


func _add_shadow(position_value: Vector2, size_value: Vector2) -> void:
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([
		Vector2(-size_value.x, 0), Vector2(-size_value.x * 0.6, -size_value.y),
		Vector2(size_value.x * 0.6, -size_value.y), Vector2(size_value.x, 0),
		Vector2(size_value.x * 0.6, size_value.y), Vector2(-size_value.x * 0.6, size_value.y),
	])
	shadow.position = position_value
	shadow.color = Color(0.03, 0.08, 0.05, 0.45)
	shadow.z_index = -1
	add_child(shadow)


func _draw() -> void:
	_draw_hollow()
	# This authored clearing sits on the same 32 px layout grid. Its transparent
	# source margins are excluded so only the painted forest floor is visible.
	draw_texture_rect_region(FERNWOOD_FLOOR, FERNWOOD_FLOOR_RECT, FERNWOOD_SOURCE_REGION)
	draw_string(ThemeDB.fallback_font, Vector2(110, 75), "BRASSLEAF SETTLEMENT", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#f0d390"))
	draw_string(ThemeDB.fallback_font, Vector2(1150, 210), "FERNWOOD MARGIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#dce7bd"))


## Plain ground and an outline, open where Fernwood leads in.
func _draw_hollow() -> void:
	var area := Rect2(HOLLOW_X, 0, WORLD_SIZE.x - HOLLOW_X, WORLD_SIZE.y)
	draw_rect(area, HOLLOW_GROUND)
	var edge := area.grow(-4)
	draw_polyline(PackedVector2Array([
		Vector2(edge.position.x, HOLLOW_ENTRANCE_TOP), edge.position,
		Vector2(edge.end.x, edge.position.y), edge.end,
		Vector2(edge.position.x, edge.end.y), Vector2(edge.position.x, HOLLOW_ENTRANCE_BOTTOM),
	]), HOLLOW_OUTLINE, 8.0)
	draw_string(ThemeDB.fallback_font, Vector2(2000, 75), "THE HOLLOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#9fb0a6"))


## Show worn cosmetics on the overworld creature of that species.
func dress_creature(creature_name: String, worn: Dictionary) -> bool:
	for creature in _creatures:
		if creature.creature_name == creature_name:
			creature.set_cosmetics(worn)
			return true
	return false


func creature_named(creature_name: String) -> VisibleCreature:
	for creature in _creatures:
		if creature.creature_name == creature_name:
			return creature
	return null
