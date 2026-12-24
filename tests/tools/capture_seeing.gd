extends SceneTree
## Pictures of what can be seen in the world: tall things in front of the player and a
## creature, the mark over whoever answers, the line with the keys, and the talks after
## the water decision. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_seeing.gd -- <folder> [width height]

var _folder := ""
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_folder = arguments[0]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(int(arguments[1]), int(arguments[2])) if arguments.size() > 2 else Vector2i(1280, 720)
	await _start()
	await _show("signpost", Vector2(1029, 408), "right")
	await _show("tree", _tree() - Vector2(9, 48), "right")
	await _show("mark", Vector2(1014, 590), "up")
	await _show("windmill", FarmsLayout.at(Vector2(110, 168)), "right")
	await _show("oak", FarmsLayout.at(Vector2(836, 654)), "up")
	await _show("farmer", FarmsLayout.at(Vector2(856, 252)), "up")
	_main.world.place_player(Vector2(1100, 900))
	await _frames(30)
	_main.pause.open()
	await _save("pause")
	_main.free()
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		await _start()
		await _closing(goes_to)
		_main.free()
	quit()


## A tall tree of the wood.
func _tree() -> Vector2:
	for thing: Node2D in get_nodes_in_group(SeeThrough.TALL):
		if thing is Sprite2D and thing.texture.get_height() > 80 and Rect2(1300, 1000, 100, 200).has_point(thing.global_position):
			return thing.global_position
	return Vector2.ZERO


func _show(picture: String, place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player._facing = facing
	_main.world.player._sprite.play("idle_" + facing)
	await _frames(45)
	await _save(picture)


func _closing(goes_to: String) -> void:
	_main.session.world_state.set_fact(&"guardian_calmed", true)
	for species: StringName in [&"mossling", &"cindervole", &"galewit", &"brackenewt", &"gloamoth"]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 6))
	_main.world.place_player(Vector2(2721, 570))
	await _frames(20)
	_main.world.get_node("Sluice")._react(goes_to)
	_main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
	await _frames(100)
	await _save(goes_to + "-familiar")
	_main.dialogue._answered.emit(-1)
	await _frames(10)
	await _save(goes_to + "-corin")
	for line in 2:
		_main.dialogue._answered.emit(-1)
	for picture: String in ["-brassleaf", "-pool", "-thanks"]:
		await _frames(100)
		await _save(goes_to + picture)
		_main.dialogue._answered.emit(-1)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Soot")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(_main)
	await _frames(10)


func _save(picture: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
