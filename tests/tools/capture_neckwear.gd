extends SceneTree
## Every cosmetic on every creature that can wear it, saved into an existing folder:
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_neckwear.gd -- <folder>
##
## neck.png and head.png have every wearer in both of its frames. sanctuary.png and
## battle.png have a few friends in the running game.

const FOREST_FLOOR := Color("#396858")
const PAGE_WIDTH := 1560
const ROW := 240
const DRESSED: Array[Array] = [
	[&"cindervole", &"green_neckerchief"], [&"kilnvole", &"knitted_scarf"], [&"mossling", &"knitted_scarf"],
	[&"mossbarrow", &"brass_bell_collar"], [&"mirewarden", &"green_neckerchief"], [&"brackenewt", &"brass_bell_collar"],
]

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	for point_name: String in ["neck", "head"]:
		await _save_wearers(point_name)

	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	for pair in DRESSED:
		_main.session.sanctuary.append(_dressed(pair[0], pair[1]))
	_main.session.friends_changed.emit()
	_main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_BACK_STEP + Vector2(-60, -40)), "up")
	await create_timer(1.0).timeout
	await _save("sanctuary")

	var party: Array[CreatureInstance] = [_dressed(&"kilnvole", &"knitted_scarf")]
	_main.session.party = party
	_main.world.place_player(Vector2(1230, 480))
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await create_timer(1.0).timeout
	await _save("battle")
	quit()


## A row for each accessory, a pair of frames for each creature, at the world's size.
func _save_wearers(point_name: String) -> void:
	var rows := AttachmentPoints.accessory_ids().filter(
		func(accessory: String) -> bool: return AttachmentPoints.accessory_point(accessory) == point_name
	).size()
	var page := ColorRect.new()
	page.color = FOREST_FLOOR
	page.size = Vector2(PAGE_WIDTH, rows * ROW)
	root.add_child(page)
	root.size = page.size
	root.content_scale_size = root.size
	var row := 0
	for accessory: String in AttachmentPoints.accessory_ids():
		if AttachmentPoints.accessory_point(accessory) != point_name:
			continue
		var left := 0.0
		for id: String in AttachmentPoints.creature_ids():
			if ContentCatalog.creature(id) == null:
				continue
			for frame in 2:
				var portrait := CreaturePortrait.new()
				page.add_child(portrait)
				portrait.display(ContentCatalog.creature(id), {point_name: accessory})
				while portrait._frame != frame:
					portrait._process(0.1)
				portrait.set_process(false)
				var size := portrait.texture.get_size() * ExplorationWorld.PIXEL
				portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				portrait.size = size
				portrait.position = Vector2(left, row * ROW + 200 - size.y)
				left += size.x - 12
		row += 1
	await _save(point_name)
	page.free()


func _dressed(id: StringName, accessory: StringName) -> CreatureInstance:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), 6)
	creature.wear(accessory)
	return creature


func _save(picture_name: String) -> void:
	for _frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture_name + ".png"))
