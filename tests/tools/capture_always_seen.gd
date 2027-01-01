extends SceneTree
## Pictures of the player where the view or something tall could hide them: at the lower
## edge of the world under the line with the keys, behind the trees at the edge of the
## Hollow, and in the rain behind a wide creature and behind a narrow one. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_always_seen.gd -- <folder> [844x390] [--touch]

## Seconds of the first day, in its evening.
const RAIN := 450.0

var _folder := ""
var _main: Main
var _touch := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := Array(OS.get_cmdline_user_args())
	_touch = arguments.has("--touch")
	arguments.erase("--touch")
	_folder = arguments[0]
	root.min_size = Vector2i.ZERO
	var size: String = arguments[1] if arguments.size() > 1 else "1280x720"
	root.size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	if _touch:
		size += "-touch"
	await _start()
	await _show("lower-edge-%s" % size, Vector2(640, 1076), "down")
	await _show("lower-edge-hollow-%s" % size, Vector2(2300, 1076), "down")
	await _show("behind-the-trunk-%s" % size, Vector2(1912, 890), "right")
	await _show("behind-the-sluice-%s" % size, Vector2(2640, 866), "up")
	_main.session.clock.seconds = RAIN
	_main.session.clock.turned.emit()
	await _behind("Mossbarrow", "behind-mossbarrow-%s" % size, 40.0)
	await _behind("Mossling", "behind-mossling-%s" % size, 20.0)
	_main.free()
	quit()


## The creature stands still where it lives, and the player so far north of it.
func _behind(creature_name: String, picture: String, north: float) -> void:
	var creature := _main.world.creature_named(creature_name)
	_main.world._wild.set_physics_process(false)
	creature.come_back()
	creature.self_modulate.a = 1.0
	await _show(picture, creature.position - Vector2(0, north), "down")
	_main.world._wild.set_physics_process(true)


func _show(picture: String, place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player._facing = facing
	_main.world.player._sprite.play("idle_" + facing)
	await _frames(90)
	await _save(picture)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Soot")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(_main)
	await _frames(10)
	if _touch:
		Prompts.use_device(Prompts.Device.TOUCH, self)
	_main.notice.text = ""
	await _frames(10)


func _save(picture: String) -> void:
	await _frames(3)
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
