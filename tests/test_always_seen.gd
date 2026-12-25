extends SceneTree
## The player is always seen: at the lower edge of the world the view goes on over it, so
## that the line with the keys and the controls on the glass lie below the player, and behind
## every tall thing of the world, however many stand in front of one another, enough of the
## player shows through.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Windows: wide, two phones held sideways, and one held upright.
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(667, 375), Vector2i(390, 844)]
const DEVICES := {"keys": Prompts.Device.KEYS, "gamepad": Prompts.Device.GAMEPAD, "touch": Prompts.Device.TOUCH}
## Along the lower edge of town, forest and Hollow, and of the farms.
const ALONG := 120
## What still shows through all that stands in front of a point of the player, at most.
const COVERED := 0.5

var failures := 0
var main: Main
var world: ExplorationWorld


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window in WINDOWS:
		for device: String in DEVICES:
			root.size = window
			await _start()
			Prompts.use_device(DEVICES[device], self)
			await _test_lower_edge("%d x %d, %s" % [window.x, window.y, device])
			main.free()
	root.size = WINDOWS[0]
	await _start()
	await _test_behind_tall_things()
	main.free()
	Prompts.use_device(Prompts.Device.KEYS, self)
	print("always seen: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Wherever the player can stand at the lower edge, nothing on the glass lies over them.
func _test_lower_edge(label: String) -> void:
	world._camera.position_smoothing_enabled = false
	world._wild.set_physics_process(false)
	var places: Array[Vector2] = []
	for x in range(ALONG / 2, ExplorationWorld.WORLD_SIZE.x, ALONG):
		places.append(Vector2(x, ExplorationWorld.WORLD_SIZE.y))
	for x in range(int(FarmsLayout.AREA.position.x) + ALONG / 2, int(FarmsLayout.AREA.end.x), ALONG * 2):
		places.append(Vector2(x, FarmsLayout.AREA.end.y - 1.0))
	var tried := 0
	for place in places:
		world.place_player(place)
		var feet := world.player.position
		if world._is_blocked(feet):
			continue
		tried += 1
		# The view has come to rest, and so has whatever fades.
		await _physics(75)
		var body := world.get_canvas_transform() * Rect2(feet + TouchControls.BODY.position, TouchControls.BODY.size)
		var window := root.get_visible_rect()
		_expect(body.position.y >= window.position.y and body.end.y <= window.end.y, "%s, %s: the player is in the window: %s" % [label, feet, body])
		for cover in _covers():
			_expect(not cover.get_global_rect().intersects(body), "%s, %s: %s lies over the player" % [label, feet, cover.name])
	_expect(tried > 20, "%s: many places at the edge: %d" % [label, tried])
	_expect(main.prompt.visible, "%s: the line with the keys is there" % label)
	world._wild.set_physics_process(true)


func _covers() -> Array[Control]:
	var covers: Array[Control] = []
	for cover: Control in get_nodes_in_group(WorldWords.COVERS):
		# What has faded lets the player show through.
		if cover.is_visible_in_tree() and cover.modulate.a > 0.5 and cover != main.notice:
			covers.append(cover)
	return covers


## Behind each tall thing, wherever the player can stand there: at most a few points of
## the player are covered by more than COVERED, all that stands in front counted together.
func _test_behind_tall_things() -> void:
	world._wild.set_physics_process(false)
	var see_through: SeeThrough = world.get_node("SeeThrough")
	var tall := _tall_things()
	var tried := 0
	var behind_several := 0
	for thing: Node2D in tall:
		var area := see_through._area(thing)
		for across: float in [0.3, 0.5, 0.7]:
			for up: float in [30.0, area.size.y * 0.35, area.size.y * 0.6]:
				var feet := Vector2(area.position.x + area.size.x * across, thing.global_position.y - up).round()
				if world._inside_world(feet, feet) != feet or world._is_blocked(feet):
					continue
				world.player.position = feet
				# Long enough for every fade to arrive.
				see_through._physics_process(1.0)
				see_through._physics_process(1.0)
				var covered := _covered_points(see_through, tall, feet)
				tried += 1
				if covered[1] > 1:
					behind_several += 1
				_expect(covered[0] <= SeeThrough.COVERED_AT_MOST, "behind %s at %s, %s: %d points of the player are covered" % [
					thing.get_parent().name, thing.global_position, feet, covered[0]
				])
	_expect(tried > 300, "the player stands behind many: %d" % tried)
	_expect(behind_several > 20, "and often behind several at once: %d" % behind_several)
	world._wild.set_physics_process(true)


## How many points of the player are covered by more than COVERED, and by how many
## things in front of them the most covered point is.
func _covered_points(see_through: SeeThrough, tall: Array[Node], feet: Vector2) -> Array[int]:
	var body := SeeThrough._body_of(world.player)
	var covered := 0
	var most := 0
	for y in SeeThrough.POINTS.y:
		for x in SeeThrough.POINTS.x:
			var point := body.position + body.size * (Vector2(x, y) + Vector2.ONE / 2) / Vector2(SeeThrough.POINTS)
			var shows := 1.0
			var over := 0
			for thing: Node2D in tall:
				if thing.global_position.y <= feet.y or thing.z_index < world.player.z_index or thing.z_index < 0:
					continue
				if not see_through._area(thing).has_point(point) or not _draws_at(see_through, thing, point):
					continue
				over += 1
				# A thing with pictures of its own in it draws each of them over the point.
				for layer in _layers(thing):
					shows *= 1.0 - thing.modulate.a
			most = maxi(most, over)
			if 1.0 - shows > COVERED:
				covered += 1
	return [covered, most]


func _draws_at(see_through: SeeThrough, thing: Node2D, point: Vector2) -> bool:
	if thing is TileMapLayer:
		return true
	var image: Image = see_through._image(see_through._texture(thing))
	return SeeThrough._is_drawn(image, thing.global_transform.affine_inverse() * point - Vector2(thing.offset))


func _layers(thing: Node2D) -> int:
	var layers := 1
	for child in thing.get_children():
		if (child is TileMapLayer or child is Sprite2D) and child.visible:
			layers += 1
	return layers


func _tall_things() -> Array[Node]:
	return get_nodes_in_group(SeeThrough.TALL).filter(func(thing: Node2D) -> bool: return thing.is_visible_in_tree())


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	world = main.world
	await _frames(3)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _frames(frames: int) -> void:
	for frame in frames:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
