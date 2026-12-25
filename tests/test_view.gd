extends SceneTree
## In every usual window size, one source pixel of the world, of a battle and of
## the start menu's picture is a whole number of screen pixels, the view shows
## nothing beyond the world, and the interface fits.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(640, 360), Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(2880, 1800), Vector2i(844, 390), Vector2i(2532, 1170), Vector2i(390, 844),
	Vector2i(1170, 2532),
]
const LAYOUT := Vector2(1280, 720)

var failures := 0
var _main: Main
var _size: Vector2i


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_sizes()
	await _test_start_menu()
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	for size in SIZES:
		await _resize(size)
		_test_interface()
		await _test_world()
		await _test_clinic()
	await _test_walking()
	await _test_battle()
	_main.free()
	print("view: %d failure(s)" % failures)
	quit(1 if failures else 0)


## What the most common windows get, so that nobody changes it unaware.
func _test_sizes() -> void:
	var world := Vector2(ExplorationWorld.WORLD_SIZE) / ExplorationWorld.PIXEL
	for expected: Array in [
		[Vector2(640, 360), 2, 1.0], [Vector2(1280, 720), 3, 2.0], [Vector2(1280, 800), 3, 2.0], [Vector2(1366, 768), 3, 2.0],
		[Vector2(1920, 1080), 4, 3.0], [Vector2(2560, 1440), 6, 4.0], [Vector2(3840, 2160), 9, 6.0],
	]:
		var window: Vector2 = expected[0]
		_expect(PixelView.world_pixel(window, PixelView.fit(window, LAYOUT), world) == expected[1], "world at %s" % window)
		_expect(PixelView.battle_pixel(window, BattleLayout.wide.view) == expected[2], "battle at %s" % window)


func _test_start_menu() -> void:
	var temporary := DirAccess.create_temp("nokomon_test_view")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	var town := menu.get_node("EveningTown")
	for size in SIZES:
		await _resize(size)
		_expect_whole(town, "start menu")
		var margin: Vector2 = Vector2.ONE * town.MARGIN
		var ground := _on_screen(town) * Rect2(-margin, Vector2(town.VIEW) + 2 * margin)
		_expect(ground.grow(0.01).encloses(Rect2(Vector2.ZERO, _size)), "start menu: the ground fills the window: %s" % ground)
		var column := (menu._list.get_parent().get_parent().get_parent() as Control).get_global_rect()
		_expect(root.get_visible_rect().encloses(column), "start menu: nothing is cut off")
	menu.free()


## It has the room it was laid out for, never fewer screen pixels than the
## stretched layout in a small window or the plain layout in a larger one.
func _test_interface() -> void:
	var layout := Vector2(PixelView.layout_for(_size))
	var stretched := PixelView.fit(_size, layout)
	var drawn := PixelView.drawn_scale(root)
	var room := root.get_visible_rect().size
	_expect(room.x >= layout.x and room.y >= layout.y, "the interface fits: %s" % room)
	_expect(drawn.x > (0.5 if stretched < 0.6 else minf(stretched, 1.0)) - 0.002, "the words stay large enough: %s" % drawn)
	if stretched >= 1.0:
		# Godot rounds the size of the layout, which moves an edge by a pixel at most.
		var error := (drawn * InventoryScreen.PIXEL).round() - drawn * InventoryScreen.PIXEL
		_expect((error * room / InventoryScreen.PIXEL).abs() < Vector2.ONE, "the interface has whole pixels: %s" % drawn)


func _test_world() -> void:
	for place: Vector2 in [Vector2(430, 500), Vector2(20, 20), Vector2(2130, 560), Vector2(2860, 1070)]:
		_main.world.place_player(place)
		await process_frame
		await process_frame
		_expect_whole(_main.world.player.get_node("Sprite"), "world")
		var seen := _on_screen(_main.world).affine_inverse() * Rect2(Vector2.ZERO, _size)
		# Below the lower edge the forest goes on, so far that the player can stand above what
		# lies over the lower edge of the window.
		var world := Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE).grow_side(SIDE_BOTTOM, WorldCamera.BEYOND)
		# Less than one screen pixel, from putting the view on whole ones.
		_expect(world.grow(1.0).encloses(seen), "only the world is seen from %s: %s" % [place, seen])
		_expect(seen.has_point(place), "the player at %s is seen" % place)


func _test_clinic() -> void:
	var clinic := _main.world.get_node("Clinic")
	for place: Vector2 in [ClinicInside.BY_FRONT_DOOR, ClinicInside.BY_BACK_STEP]:
		clinic._put_player(ClinicInside.at(place), "up")
		await process_frame
		await process_frame
		_expect_whole(_main.world.player.get_node("Sprite"), "clinic")
		var seen := _on_screen(_main.world).affine_inverse() * Rect2(Vector2.ZERO, _size)
		_expect(seen.has_point(ClinicInside.at(place)), "the player in the clinic is seen")
		if _size.x > _size.y:
			var shown: Rect2 = ClinicInside.VIEWS[ClinicInside.area_at(ClinicInside.at(place))]
			var room := Rect2(ClinicInside.at(shown.position), shown.size * ClinicInside.PIXEL)
			_expect(room.grow(1.0).encloses(seen), "only this part of the clinic is seen: %s" % seen)
	clinic._put_player(Vector2(430, 500), "down")


## The world moves by whole screen pixels under the gliding camera.
func _test_walking() -> void:
	for size: Vector2i in [Vector2i(640, 360), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		await _resize(size)
		_main.world.place_player(Vector2(1000, 500))
		await process_frame
		var start := _on_screen(_main.world).origin
		Input.action_press("move_right")
		for frame in 20:
			await physics_frame
			await process_frame
			var moved := _on_screen(_main.world).origin
			_expect(moved.distance_to(moved.round()) < 0.01, "the view lies on whole pixels: %s" % moved)
		Input.action_release("move_right")
		_expect(_on_screen(_main.world).origin.x < start.x - 10, "the view follows the player")


func _test_battle() -> void:
	_main.session.party.assign([
		CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5), CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5)
	])
	Engine.time_scale = 30.0
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	var actor := _main.battle.actors[0]
	for fighter in _main.session.party:
		actor.stand(fighter)
		var texture := fighter.definition.battle_texture
		for size in SIZES:
			await _resize(size)
			var drawn := _on_screen(actor.portrait).get_scale().abs() * actor.portrait.size / actor.portrait.texture.get_size()
			# A small window shows every second pixel of the large sprites.
			if texture.get_height() > VisibleCreature.LARGEST_PIXEL_ART and drawn.x < 0.9:
				drawn *= 2.0
			_expect(drawn.x > 0.9 and drawn.distance_to(drawn.round()) < 0.002, "battle: %s has whole pixels: %s" % [fighter.definition.id, drawn])
			var view := _on_screen(_main.battle._view)
			if minf(_size.x, _size.y) >= 360 and _size.x > _size.y:
				_expect(view.get_scale().distance_to(view.get_scale().round()) < 0.002, "battle: the backdrop has whole pixels")
			var shown := view * Rect2(Vector2.ZERO, BattleLayout.for_window(_size).view)
			_expect(Rect2(Vector2.ZERO, _size).grow(1.0).encloses(shown), "battle: nothing is cut off: %s" % shown)
			_expect(shown.size.x > _size.x * 0.6 or shown.size.y > _size.y * 0.6, "battle: it is not lost in the window: %s" % shown)


func _resize(size: Vector2i) -> void:
	_size = size
	# The game allows no window as small as a phone's, but a browser does.
	root.min_size = Vector2i.ZERO
	root.size = size
	await process_frame
	await process_frame


func _on_screen(item: CanvasItem) -> Transform2D:
	return root.get_stretch_transform() * item.get_global_transform_with_canvas()


## The items are drawn at the scale of their own pixels.
func _expect_whole(item: CanvasItem, where: String) -> void:
	var pixel := _on_screen(item).get_scale()
	_expect(pixel.x > 1.9 and pixel.distance_to(pixel.round()) < 0.002, "%s: whole pixels: %s" % [where, pixel])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d: %s" % [_size.x, _size.y, label])
