extends SceneTree
## Ampust and Srmimilghel in every cosmetic, cut out of the running game, saved into an
## existing folder:
##
##     godot --path . --script res://tests/tools/capture_hand_drawn.gd -- <folder> 1280 720
##
## battle, sanctuary and party have a row for each creature and a column for each
## cosmetic; the -screen pictures show the whole window. Main is not the current scene
## here, so no save file is touched.

const WEARERS: Array[StringName] = [&"ampust", &"srmimilghel"]
const ITEMS: Array[StringName] = [
	&"bowler_hat", &"straw_boater", &"copper_goggles", &"green_neckerchief", &"brass_bell_collar", &"knitted_scarf",
	&"railway_spectacles", &"marigold_wreath", &"moth_silk_ribbon", &"antler_badge",
]

var _folder: String
var _size: String
var _main: Main
var _friends: Array[CreatureInstance] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_size = args[1]
	root.size = Vector2i(int(args[1]), int(args[2]))
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	for id in WEARERS:
		_friends.append(CreatureInstance.new(ContentCatalog.creature(id), 6))
	var party: Array[CreatureInstance] = [_friends[0], _friends[1]]
	for id: StringName in [&"mossling", &"brackenewt", &"mossbarrow", &"gloamoth"]:
		party.append(CreatureInstance.new(ContentCatalog.creature(id), 6))
	party[2].wear(&"straw_boater")
	party[3].wear(&"brass_bell_collar")
	party[4].wear(&"knitted_scarf")
	_main.session.party = party
	await _party_screen()
	await _sanctuary()
	await _battle()
	quit()


func _party_screen() -> void:
	_main.party_screen.open_party()
	var rows: Array[Array] = [[], []]
	for item in ITEMS:
		_dress(item)
		_main.party_screen._show_party()
		await _frames(3)
		var screen := await _screen()
		for index in 2:
			rows[index].append(_cut(screen, _on_screen(_main.party_screen._cards[index]).grow_individual(0, 0, -140, 0)))
		if item == &"knitted_scarf":
			_friends[0].wear(&"bowler_hat")
			_friends[1].wear(&"straw_boater")
			_main.party_screen._show_party()
			await _frames(3)
			_save(await _screen(), "party-screen")
	_main.party_screen.hide()
	_save_sheet(rows, "party")


## Both stand beside two common creatures.
func _sanctuary() -> void:
	_main.session.sanctuary.append_array(_main.session.party.slice(0, 4))
	_main.session.friends_changed.emit()
	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(Vector2(150, 110)), "up")
	_main.world.set_player_input_enabled(false)
	var places := [Vector2(130, 50), Vector2(222, 50), Vector2(165, 78), Vector2(255, 90)]
	for index in 4:
		clinic.inside.guests[index].stand_at(ClinicInside.at(places[index]))
	await _frames(20)
	var rows: Array[Array] = [[], []]
	for item in ITEMS:
		_dress(item)
		_main.session.friends_changed.emit()
		await _frames(3)
		var screen := await _screen()
		for index in 2:
			var guest: ClinicGuest = clinic.inside.guests[index]
			var feet := guest.get_global_transform_with_canvas() * Vector2(0, VisibleCreature.GROUND)
			rows[index].append(_cut(screen, Rect2(feet - Vector2(90, 110), Vector2(180, 130))))
		if item == &"brass_bell_collar":
			_save(screen, "sanctuary-screen")
	_save_sheet(rows, "sanctuary")
	_main.session.sanctuary.clear()
	_main.session.friends_changed.emit()


func _battle() -> void:
	var rows: Array[Array] = [[], []]
	_main.world.place_player(Vector2(1230, 480))
	for index in 2:
		_main.session.swap_places(0, index)
		_main.world.set_player_input_enabled(true)
		_main.world.start_encounter(_main.world.creature_named("Cindervole"))
		while _main.battle.menu.get_child_count() == 0:
			await process_frame
		await create_timer(1.0).timeout
		var actor := _main.battle.actors[0]
		for item in ITEMS:
			_dress(item)
			actor.portrait.cosmetic_layer.cosmetics = _friends[index].cosmetics.duplicate()
			actor.portrait.cosmetic_layer.queue_redraw()
			await _frames(3)
			var screen := await _screen()
			var feet := actor.get_global_transform_with_canvas()
			var reach := Vector2(75, 105)
			rows[index].append(_cut(screen, feet * Rect2(-reach.x, -reach.y, reach.x * 2, reach.y + 12)))
			if item == [&"knitted_scarf", &"straw_boater"][index]:
				_save(screen, "battle-screen-" + WEARERS[index])
		(_main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
		await _main.battle.hidden
		await _frames(3)
		_main.session.swap_places(0, index)
	_save_sheet(rows, "battle")


func _dress(item: StringName) -> void:
	for friend in _friends:
		friend.cosmetics.clear()
		friend.wear(item)


func _on_screen(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## `place` is in the units of the viewport, the picture in pixels of the window.
func _cut(screen: Image, place: Rect2) -> Image:
	var scale := Vector2(screen.get_size()) / root.get_visible_rect().size
	return screen.get_region(Rect2i(Rect2(place.position * scale, place.size * scale)))


func _save_sheet(rows: Array[Array], picture: String) -> void:
	var cell := Vector2i.ZERO
	for row in rows:
		for image: Image in row:
			cell = cell.max(image.get_size())
	var sheet := Image.create(cell.x * ITEMS.size(), cell.y * rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].size():
			var image: Image = rows[y][x]
			sheet.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, y) * cell)
	_save(sheet, picture)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _screen() -> Image:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	return picture


func _save(image: Image, picture: String) -> void:
	image.save_png(_folder.path_join("%s-%s.png" % [picture, _size]))
