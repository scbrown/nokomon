extends SceneTree
## The packs in the start menu, sideways and upright, as the player sees them. Uses a temporary save only.
##
##     godot --path . --script res://tests/tools/capture_packs.gd -- <folder>

const CREATURE := "res://src/data/creatures/mossling.tres"

var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var temporary := DirAccess.create_temp("nokomon_capture_packs")
	Packs.open(temporary.get_current_dir().path_join("save.json"))
	var town := load("res://assets/gen/scenery_house_red_lit.png") as Texture2D
	var changed := town.get_image()
	changed.convert(Image.FORMAT_RGBA8)
	for y in changed.get_height():
		for x in changed.get_width():
			var color := changed.get_pixel(x, y)
			if color.a > 0.0:
				changed.set_pixel(x, y, Color(color.b, color.g, color.r, color.a))
	for pack: Dictionary in [
		{"id": "blue-houses", "name": "Blue Houses", "by": "A Friend", "about": "The red house at the edge of the town is blue.",
			"picture": _packed(changed), "changes": [{"do": "picture", "path": town.resource_path, "png": _packed(changed)}]},
		{"id": "strong-moss", "name": "Strong Moss", "about": "Mossling hits harder.", "changes": [_attack(20)]},
		{"id": "stronger-moss", "name": "Stronger Moss", "changes": [_attack(30)]},
	]:
		pack.merge({"nokopack": 1, "made_for": "1a2b3c4d"})
		var added := Packs.add(JSON.stringify(pack).to_utf8_buffer())
		assert(added.problem.is_empty(), added.problem)
	Packs.turn(Packs.all()[2], false)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844)]:
		root.size = size
		var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
		menu.store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
		root.add_child(menu)
		menu._show_settings()
		await _save("settings-%dx%d" % [size.x, size.y])
		menu._on_picked(StartMenu.PACKS)
		await _save("list-%dx%d" % [size.x, size.y])
		menu._on_picked(&"pack_0")
		await _save("one-%dx%d" % [size.x, size.y])
		menu.free()
	Sound.fall_silent()
	quit()


static func _attack(value: int) -> Dictionary:
	return {"do": "set", "path": CREATURE, "property": "attack", "value": value}


static func _packed(image: Image) -> String:
	return Marshalls.raw_to_base64(image.save_png_to_buffer())


func _save(name: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
