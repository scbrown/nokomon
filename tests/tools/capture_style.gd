extends SceneTree
## All the art side by side, by group, in the running world and at its real size:
##
##     godot --path . --script res://tests/tools/capture_style.gd -- <folder> [sheet...]
##
## A sheet is a list of rows. Each row has a ground and the pictures that stand on
## it: a name in assets/gen/, "person:animation" for people and the familiar, or
## "=species" for one of the two authored sprites, which keep their own grain. The
## player stands in most sheets, to compare with.
##
## The Hollow, the clinic and the interface are pictures of the game itself.

const PIXEL := ExplorationWorld.PIXEL
const WIDTH := 1280
## Far below the world and the clinic.
const PLACE := Vector2(0, 6000)
const GAP := 5
const LABEL_HEIGHT := 9
const PLAIN := {"S": Color("#e2d3ad"), "D": Color("#173f39"), "H": Color("#172422")}
const WALKS: Array[String] = ["idle_down", "idle_left", "idle_up", "idle_right", "walk_down", "walk_left"]
const PEOPLE: Array[String] = ["corin", "doctor", "mill_keeper", "elder", "porter", "child"]
const SHEETS := {
	"creatures": [
		["F", ["mossling_idle_0", "mossling_idle_1", "mossbarrow_idle_0", "mossbarrow_idle_1", "cindervole_idle_0", "cindervole_idle_1", "kilnvole_idle_0", "kilnvole_idle_1", "player:idle_down"]],
		["F", ["brackenewt_idle_0", "brackenewt_idle_1", "mirewarden_idle_0", "mirewarden_idle_1", "gloamoth_idle_0", "gloamoth_idle_1", "antlermoth_guardian_idle_0", "antlermoth_guardian_roused"]],
		["P", ["mossling_idle_0", "mossbarrow_idle_0", "cindervole_idle_0", "kilnvole_idle_0", "brackenewt_idle_0", "mirewarden_idle_0", "gloamoth_idle_0", "familiar:idle_left", "player:idle_down"]],
		["E", ["=ampust", "=srmimilghel", "antlermoth_guardian_idle_1", "antlermoth_guardian_calmed", "familiar_glow:idle_left"]],
	],
	"town": [
		["E", ["scenery_house_red_lit", "scenery_house_ochre_dark", "scenery_clinic", "mill_turning_0", "player:idle_up"]],
		["P", ["cold_locomotive", "scenery_signpost", "scenery/lamp_lit", "scenery/lamp_dark", "scenery_bench", "scenery_barrel", "scenery_crate", "scenery_fence", "scenery_planks", "scenery_rail", "window_shuttered", "elder:idle_left"]],
		["E", ["garden_cabbage_green", "garden_beans_green", "garden_squash_green", "garden_cabbage_brown", "garden_beans_brown", "garden_squash_brown", "mill_standing", "sluice_shut", "sluice_town", "sluice_pool", "mill_keeper:idle_down"]],
	],
	"forest": [
		["F", ["scenery_tree_oak", "scenery_tree_fir", "scenery_tree_birch", "scenery_shrub_berry", "scenery_shrub_fern", "scenery_ferns", "scenery_grass", "scenery_stone_mossy", "scenery_stones", "scenery_flowers_gold", "scenery_flowers_pale", "player:idle_right"]],
		["F", ["pool_full", "pool_low", "pool_dry", "pool_scum", "mossling_idle_0"]],
		["F", ["reeds_green", "reeds_choked", "reeds_dry", "snag_log", "snag_stump", "snag_brush", "newt_tracks", "brackenewt_idle_0", "sanctuary_tree", "scenery_fence"]],
	],
	"clinic": [
		["I", ["clinic_bed", "clinic_bed_open", "clinic_cabinet", "clinic_stove_0", "clinic_desk", "clinic_plant_fern", "clinic_plant_aloe", "clinic_nest", "clinic_rug", "doctor:idle_down"]],
		["F", ["sanctuary_shelter", "sanctuary_trough", "sanctuary_straw", "sanctuary_tree", "clinic_door_back", "clinic_window", "clinic_herbs", "player:idle_down"]],
	],
	"icons": [
		["S", ["item_field_journal", "item_wayfinder_compass", "item_signal_whistle", "item_railway_pass", "item_clinic_letter", "item_moss_biscuit", "item_honeyed_seed", "item_copper_scrap", "item_ghostcap_spores"]],
		["D", ["item_copper_goggles", "item_green_neckerchief", "item_straw_boater", "item_bowler_hat", "item_brass_bell_collar", "item_knitted_scarf", "pocket_tools", "pocket_key_items", "pocket_treats", "pocket_cosmetics", "pocket_materials", "satchel_badge"]],
		["D", ["copper_goggles", "green_neckerchief", "straw_boater", "bowler_hat", "brass_bell_collar", "knitted_scarf"]],
	],
	"battle-icons": [
		["D", ["battle/affinity_fire", "battle/affinity_water", "battle/affinity_earth", "battle/affinity_air", "battle/affinity_plant", "battle/affinity_ice", "battle/affinity_ghost", "battle/affinity_mystic", "battle/affinity_poison", "battle/affinity_bug", "battle/affinity_beast", "battle/affinity_electric", "battle/affinity_fungus", "battle/affinity_dragon"]],
		["D", ["battle/status_scorched", "battle/status_poisoned", "battle/status_soaked", "battle/status_rooted", "battle/status_dazed", "battle/status_drowsy", "battle/intent_strike", "battle/intent_guard", "battle/intent_hinder", "battle/intent_recover", "battle/command_techniques", "battle/command_instinct", "battle/command_switch", "battle/command_withdraw"]],
		["S", ["battle/button_techniques", "battle/button_techniques_focus", "battle/button_instinct", "battle/button_switch", "battle/button_withdraw", "battle/card_player", "battle/card_opponent", "battle/medallion_player", "battle/medallion_opponent"]],
	],
}

var _main: Main
var _world: ExplorationWorld
var _camera: Camera2D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	var folder := words[0]
	var wanted := words.slice(1)
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(_main)
	_world = _main.world
	_world.set_player_input_enabled(false)
	# Nobody moves, so that every run takes the same pictures.
	_world._wild.set_physics_process(false)
	_main.get_node("Interface/Hud").hide()
	_camera = root.get_camera_2d()
	_camera.position_smoothing_enabled = false
	for sheet: String in SHEETS:
		if wanted.is_empty() or sheet in wanted:
			await _show_sheet(folder.path_join(sheet + ".png"), SHEETS[sheet])
	if wanted.is_empty() or "people" in wanted:
		await _show_sheet(folder.path_join("people.png"), _people())
	if wanted.is_empty() or "hollow" in wanted:
		await _show_hollow(folder.path_join("hollow.png"))
	quit()


## Everybody in every direction, first on the town's earth, then on the grass.
func _people() -> Array:
	var rows := []
	for pair: Array in [["player", "corin"], ["doctor", "mill_keeper"], ["elder", "porter"], ["child", "familiar"]]:
		var row: Array[String] = []
		for person: String in pair:
			for animation in WALKS:
				if _frames(person).has_animation(animation):
					row.append("%s:%s" % [person, animation])
		rows.append(["E" if rows.size() % 2 == 0 else "F", row])
	rows.append(["S", ["corin_portrait", "doctor_portrait", "mill_keeper_portrait", "familiar_portrait", "familiar_portrait_glow"]])
	return rows


func _show_sheet(path: String, rows: Array) -> void:
	var sheet := Node2D.new()
	sheet.position = PLACE
	sheet.z_index = 10
	_world.add_child(sheet)
	var top := 0
	for row: Array in rows:
		top = _add_row(sheet, row[0], row[1], top)
	var view := Vector2i(WIDTH, top * PIXEL)
	_camera.top_level = true
	_camera.limit_bottom = 100000
	_camera.global_position = PLACE + Vector2(view) / 2
	await _save(path, view)
	sheet.free()


## Lay one row, as many lines as it needs. Returns where the next row begins, in
## source pixels.
func _add_row(sheet: Node2D, ground: String, names: Array, top: int) -> int:
	var line: Array[Node2D] = []
	var texts: Array[String] = []
	var left := GAP
	var height := 0
	for picture_name: String in names + [""]:
		var picture := _picture(picture_name) if not picture_name.is_empty() else null
		var size := _size(picture) if picture != null else Vector2i.ZERO
		if picture == null or (left + size.x + GAP) * PIXEL > WIDTH:
			_lay_ground(sheet, ground, Rect2i(0, top, WIDTH / PIXEL + 1, height + LABEL_HEIGHT + GAP))
			for index in line.size():
				sheet.add_child(line[index])
				line[index].position.y = (top + GAP + height) * PIXEL
				_label(sheet, texts[index], line[index].position, ground)
			top += height + LABEL_HEIGHT + GAP
			line.clear()
			texts.clear()
			left = GAP
			height = 0
		if picture != null:
			picture.position.x = (left + size.x / 2) * PIXEL
			left += maxi(size.x, 22) + GAP
			height = maxi(height, size.y)
			line.append(picture)
			texts.append(picture_name.get_file().trim_prefix("scenery_").trim_prefix("=").trim_prefix("item_"))
	return top


## A picture that stands with the middle of its lower edge at its place.
func _picture(picture_name: String) -> Node2D:
	if picture_name.contains(":"):
		var parts := picture_name.split(":")
		var person := AnimatedSprite2D.new()
		person.sprite_frames = _frames(parts[0])
		person.animation = parts[1]
		person.offset = Vector2(0, -12)
		WorldArt.cast_shadow(person, -1)
		return _scaled(person, PIXEL)
	var sprite := Sprite2D.new()
	var authored := picture_name.begins_with("=")
	if picture_name.begins_with("familiar_portrait"):
		sprite.texture = Familiar.portrait_of(picture_name.trim_prefix("familiar_portrait"))
	elif authored:
		sprite.texture = load("res://assets/creatures/%s/battle.png" % picture_name.substr(1))
	else:
		sprite.texture = WorldArt.generated(picture_name)
	var size := sprite.texture.get_size()
	if authored:
		sprite.region_enabled = true
		sprite.region_rect = sprite.texture.get_image().get_used_rect()
		size = sprite.region_rect.size
	sprite.centered = false
	sprite.offset = Vector2(-int(size.x) / 2, -size.y)
	# The frames of the satchel are built at the size of the screen.
	return _scaled(sprite, 1 if authored else PIXEL)


func _scaled(node: Node2D, zoom: int) -> Node2D:
	node.scale = Vector2.ONE * zoom
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return node


func _size(picture: Node2D) -> Vector2i:
	if picture is AnimatedSprite2D:
		return Vector2i(24, 24)
	var sprite := picture as Sprite2D
	var size := sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size()
	return Vector2i((size * sprite.scale / PIXEL).ceil())


func _frames(person: String) -> SpriteFrames:
	if person.begins_with("familiar"):
		return Familiar.frames_of(person.trim_prefix("familiar"))
	for path: String in ["res://assets/people/%s_frames.tres", "res://assets/gen/%s/%s_frames.tres"]:
		var full := path % ([person, person] if path.count("%s") == 2 else [person])
		if ResourceLoader.exists(full):
			return load(full)
	return null


## E earth, F forest floor and P path as in the world, I the floor of the clinic,
## and plain colors of the interface.
func _lay_ground(sheet: Node2D, ground: String, area: Rect2i) -> void:
	var window := Control.new()
	window.clip_contents = true
	window.position = Vector2(area.position * PIXEL)
	window.size = Vector2(area.size * PIXEL)
	sheet.add_child(window)
	if PLAIN.has(ground):
		var color := ColorRect.new()
		color.color = PLAIN[ground]
		color.size = window.size
		window.add_child(color)
		return
	var layer := TileMapLayer.new()
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	window.add_child(layer)
	var cell := Vector2i.ZERO
	if ground == "I":
		var source := TileSetAtlasSource.new()
		source.texture = ClinicInside.TILES
		source.texture_region_size = Vector2i.ONE * ClinicInside.TILE
		source.create_tile(Vector2i.ZERO)
		layer.tile_set = TileSet.new()
		layer.tile_set.tile_size = source.texture_region_size
		layer.tile_set.add_source(source)
	else:
		layer.tile_set = WorldScenery.GROUND
		cell = WorldScenery._tiles_by_corners()[ground.repeat(4)][0]
	for y in ceili(area.size.y / 32.0):
		for x in ceili(area.size.x / 32.0):
			layer.set_cell(Vector2i(x, y), 0, cell)


func _label(sheet: Node2D, words: String, feet: Vector2, ground: String) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color("#172422") if ground in ["S", "P", "I"] else Color("#f3e6bd"))
	sheet.add_child(label)
	label.position = Vector2(feet.x - label.get_minimum_size().x / 2, feet.y + 6).round()


## The lit Hollow around the guardian, as the player sees it.
func _show_hollow(path: String) -> void:
	_camera.top_level = false
	_camera.position = Vector2.ZERO
	_camera.limit_bottom = ExplorationWorld.WORLD_SIZE.y
	_world.place_player(Vector2(2250, 560))
	await create_timer(1.5).timeout
	await _save(path, Vector2i(1280, 720))


func _save(path: String, view: Vector2i) -> void:
	root.size = view
	root.content_scale_size = view
	for _frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
