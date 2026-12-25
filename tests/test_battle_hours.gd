extends SceneTree
## The picture behind a battle has the light and the rain of the world, and whoever
## battles stands out in it as well as by day. It never touches the rules.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const TOWN := Vector2(1000, 500)
const FOREST := Vector2(1360, 740)
const HOLLOW := Vector2(2350, 512)
## Day and seconds.
const DAY := Vector2(2, 90)
const EVENING := Vector2(2, 480)
const NIGHT := Vector2(2, 650)
const RAIN := Vector2(2, 180)
const NIGHT_RAIN := Vector2(3, 640)
## The share of its contrast by day that a creature keeps at every hour, and the least that
## any has. The least readable one by day has 2.6 to 1.
const LEAST_SHARE := 0.75
const LEAST_CONTRAST := 2.5
## From here on everybody is plain to see, the usual limit for pictures, and may lose more.
const CLEAR_CONTRAST := 3.0
const TEXT_CONTRAST := 4.5

var failures := 0
var _main: Main
var _screen: BattleScreen


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_creatures_stand_out()
	_test_text_has_its_own_ground()
	_test_drawn_once()
	Engine.time_scale = 20.0
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	await _test_hours()
	await _test_less_movement()
	await _test_rules()
	_main.free()
	print("battle hours: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Along the edge of each creature: how clearly it, or its outline, differs from what is
## behind it. Half of the edge has at least the contrast that is compared here.
func _test_creatures_stand_out() -> void:
	var lights: Array[Color] = [Color.WHITE]
	for day in range(1, 5):
		for seconds in range(0, int(WorldClock.DAY_SECONDS), 30):
			var clock := WorldClock.new()
			clock.day = day
			clock.seconds = seconds
			if not lights.has(clock.light()):
				lights.append(clock.light())
	_expect(lights.size() > 15, "many hours: %d" % lights.size())
	var lowest := 100.0
	var smallest_share := 100.0
	for layout: BattleLayout in [BattleLayout.wide, BattleLayout.upright]:
		for place: StringName in BattleBackdrop.UNDER_THE_SKY:
			var picture := BattleArt.texture("backdrop_" + place).get_image()
			var painted := BattleBackdrop.new(layout.feet_in_picture())
			var shine := painted._paint_lights(place)
			painted.free()
			for species in ContentCatalog.creatures():
				var least: Array[float] = [100.0, 100.0]
				for side in 2:
					var edge := _edge_of(species, layout.feet_in_picture()[side], side)
					var by_day := 0.0
					for light in lights:
						var contrast := _contrast_along(edge, picture, shine, light)
						if light == Color.WHITE:
							by_day = contrast
							least[0] = minf(least[0], contrast)
							continue
						least[1] = minf(least[1], contrast)
						lowest = minf(lowest, contrast)
						smallest_share = minf(smallest_share, contrast / by_day)
						_expect(contrast >= LEAST_CONTRAST and contrast >= minf(LEAST_SHARE * by_day, CLEAR_CONTRAST), "%s in the %s: %.2f in %s, %.2f by day" % [species.id, place, contrast, light, by_day])
				print("| %s | %s | %.2f | %.2f |" % [species.id, place, least[0], least[1]])
	print("creatures: contrast at least %.2f to 1, and %.0f %% of that by day" % [lowest, 100 * smallest_share])


## For every second row of the picture on the field: where its left and right end are, and
## the brightness of its pixels there, from outside to inside.
func _edge_of(species: CreatureDefinition, feet: Vector2, side: int) -> Array[Array]:
	# A copy: the picture of the texture itself must not be mirrored for the next one.
	var picture: Image = species.battle_texture.get_image().duplicate()
	picture.convert(Image.FORMAT_RGBA8)
	var used := picture.get_used_rect()
	var zoom := BattleActor.pixel_scale(species.battle_texture, used, BattleActor.VIEW_SCALE)
	if side == BattleState.PLAYER:
		picture.flip_x()
		used = picture.get_used_rect()
	var body := picture.get_region(used)
	body.resize(roundi(used.size.x * zoom), roundi(used.size.y * zoom), Image.INTERPOLATE_NEAREST)
	var corner := Vector2i(feet) - Vector2i(body.get_width() / 2, body.get_height())
	var result: Array[Array] = []
	for y in range(0, body.get_height(), 2):
		var solid := range(body.get_width()).filter(func(x: int) -> bool: return body.get_pixel(x, y).a > 0.5)
		if solid.size() < 8:
			continue
		for end: Array in [[solid[0], 1], [solid[-1], -1]]:
			var inside: Array[float] = []
			for step in 8:
				var color := body.get_pixel(clampi(end[0] + step * end[1], 0, body.get_width() - 1), y)
				if color.a > 0.5:
					inside.append(_brightness(color))
			result.append([corner + Vector2i(end[0] - 2 * end[1], y), inside])
	return result


func _contrast_along(edge: Array[Array], picture: Image, shine: Image, light: Color) -> float:
	var found: Array[float] = []
	for point in edge:
		var at: Vector2i = point[0]
		var drawn := picture.get_pixelv(at)
		var behind := _brightness(drawn if light == Color.WHITE else BattleBackdrop.lit(drawn, shine.get_pixelv(at), light))
		var best := 1.0
		for inside: float in point[1]:
			best = maxf(best, _contrast(inside, behind))
		found.append(best)
	found.sort()
	return found[found.size() / 2]


## Letters, health and signs lie on frames that nothing behind them shines through, so the
## hour cannot change them. This holds every frame to that, and the letters to their own.
func _test_text_has_its_own_ground() -> void:
	for id: String in BattleArt.MARGINS:
		var looks: Array[String] = [id]
		if id == "button":
			looks.clear()
			for command: String in ["techniques", "instinct", "switch", "withdraw"]:
				looks.append_array(["button_%s" % command, "button_%s_focus" % command, "button_%s_disabled" % command])
		for look in looks:
			# The health bar is drawn by hand on its trough.
			if not ResourceLoader.exists(BattleArt.FOLDER + look + ".png"):
				continue
			var frame := BattleArt.texture(look).get_image()
			var margins: Array = BattleArt.MARGINS[id]
			for y in range(margins[1] / 2, frame.get_height() - margins[3] / 2):
				for x in range(margins[0] / 2, frame.get_width() - margins[2] / 2):
					if frame.get_pixel(x, y).a < 1.0:
						_expect(false, "%s has a hole at %d, %d" % [look, x, y])
						return
	for case: Array in [["card_opponent", BattleArt.CREAM, Vector2i(12, 12)], ["card_player", BattleArt.INK, Vector2i(12, 8)]]:
		var ground := BattleArt.texture(case[0]).get_image().get_pixelv(case[2])
		var contrast := _contrast(_brightness(case[1]), _brightness(ground))
		_expect(contrast >= TEXT_CONTRAST, "letters on %s: %.1f" % [case[0], contrast])
		print("letters on %s: %.1f to 1 at every hour" % [case[0], contrast])


## The light of the hour is worked out for each pixel at every step of the rain. So the
## picture and what goes on beside it fill the view that shakes, and nothing lies twice.
func _test_drawn_once() -> void:
	var picture := Rect2(Vector2.ZERO, BattleBackdrop.VIEW)
	var together := picture
	var area := picture.get_area()
	for side in BattleBackdrop.edges():
		_expect(not side.intersects(picture), "%s is beside the picture" % side)
		together = together.merge(side)
		area += side.get_area()
	_expect(together == BattleBackdrop._whole_area(), "the view is filled: %s" % together)
	_expect(area == together.get_area(), "and everything in it is drawn once")


func _test_hours() -> void:
	var backdrop := _screen._backdrop
	_expect(backdrop.get_index() == 0, "everybody and every card is in front of it")
	await _show(TOWN, DAY)
	_expect(backdrop.material == null and not backdrop._air.visible, "by day the picture is as it was drawn")
	await _show(TOWN, EVENING)
	_expect(backdrop.material != null and backdrop._light.is_equal_approx(_light_at(EVENING)), "in the evening it has the light of the evening")
	await _show(TOWN, NIGHT)
	_expect(backdrop._shade.get_shader_parameter("lamp_strength") == 1.0, "at night the lamp burns")
	_expect(backdrop._paint_lights(&"town").get_pixel(287, 70).r == 1.0, "in its glass")
	_expect(backdrop._fireflies == 1.0 and backdrop._rain == 0.0 and backdrop._air.visible, "with fireflies in the dry night")
	await _show(FOREST, RAIN)
	_expect(backdrop._rain == 1.0 and backdrop._fireflies == 0.0 and backdrop._air.visible, "drops in the rain")
	_expect(backdrop.texture.resource_path.ends_with("backdrop_forest.png"), "over the same picture")
	await _show(FOREST, NIGHT_RAIN)
	_expect(backdrop._rain == 1.0 and backdrop._fireflies == 0.0, "no fireflies in the rain")
	await _show(HOLLOW, NIGHT_RAIN)
	_expect(backdrop.material == null and not backdrop._air.visible, "neither the hour nor the rain reaches the Hollow")
	var seconds := _main.session.clock.seconds
	await _show(HOLLOW, Vector2(3, seconds))
	_expect(_main.session.clock.seconds < seconds + 1.0, "a battle takes no time")


## Steps in one second: many while drops fall, few without them.
func _test_less_movement() -> void:
	Engine.time_scale = 1.0
	_expect(Settings.shaking_and_flashes, "a test begins with all movement")
	for case: Array in [[RAIN, true, 12, 16], [RAIN, false, 1, 3], [NIGHT, true, 6, 9], [NIGHT, false, 0, 1]]:
		Settings.shaking_and_flashes = case[1]
		_begin(FOREST, case[0])
		await _until_menu()
		await process_frame
		var step := _screen._backdrop._step
		await create_timer(1.0).timeout
		var steps := _screen._backdrop._step - step
		_expect(steps >= case[2] and steps <= case[3], "%s: %d steps" % [case, steps])
		await _withdraw()
	Settings.shaking_and_flashes = true
	Engine.time_scale = 20.0


## The same choices give the same battle at noon and in the rainy night.
func _test_rules() -> void:
	var told: Array[String] = []
	for moment: Vector2 in [DAY, NIGHT_RAIN]:
		_begin(FOREST, moment)
		await _until_menu()
		for turn in 2:
			_screen._chosen.emit(_screen.state.available_actions(BattleState.PLAYER)[0])
			await process_frame
			await _until_menu()
		told.append(var_to_str(_screen.state.to_dict()))
		await _withdraw()
	_expect(told[0] == told[1], "no rule knows of the hour")


func _light_at(moment: Vector2) -> Color:
	var clock := WorldClock.new()
	clock.day = int(moment.x)
	clock.seconds = moment.y
	return clock.light()


func _show(place: Vector2, moment: Vector2) -> void:
	_begin(place, moment)
	await _until_menu()
	await _withdraw()


func _begin(place: Vector2, moment: Vector2) -> void:
	_main.session.clock.day = int(moment.x)
	_main.session.clock.seconds = moment.y
	_main.session.party.assign([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 9)])
	_main.world.place_player(place)
	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 9)] as Array[CreatureInstance], BattleState.Kind.WILD)


func _until_menu() -> void:
	while _screen.menu.get_child_count() == 0:
		await process_frame


func _withdraw() -> void:
	(_screen.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	while _screen.visible:
		await process_frame
	await process_frame


static func _brightness(color: Color) -> float:
	return color.srgb_to_linear().get_luminance()


static func _contrast(one: float, other: float) -> float:
	return (maxf(one, other) + 0.05) / (minf(one, other) + 0.05)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
