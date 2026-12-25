extends SceneTree
## Pictures of everything that is worn in the running game, into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_cosmetics.gd -- <folder> 1280 720
##
## Main is not the current scene here, so no save file is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const ITEMS: Array[StringName] = [
	&"copper_goggles", &"bowler_hat", &"straw_boater", &"green_neckerchief", &"brass_bell_collar", &"knitted_scarf",
	&"railway_spectacles", &"marigold_wreath", &"moth_silk_ribbon", &"antler_badge",
]
const DIRECTIONS: Array[String] = ["down", "left", "right", "up"]
## Animation and frame of each picture in the sheets.
const POSES: Array[Array] = [["idle_", 0], ["walk_", 1], ["rest_", 0]]
## The part of the screen around the familiar's feet that goes into a sheet.
const CUT := Rect2i(-42, -78, 84, 90)
## Bare earth where the path leaves the town.
const OPEN_GROUND := Vector2(1095, 510)

var _folder: String
var _size: String
var _main: Main
var _session: GameSession


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	_size = args[1]
	root.size = Vector2i(int(args[1]), int(args[2]))
	_main = load("res://src/main/main.tscn").instantiate()
	_session = _main.session
	_session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_main.prompt.hide()
	for id in ITEMS:
		if _session.inventory.find_entry(id) == null:
			_session.inventory.add_item(ContentCatalog.item(id))

	if _size == "1280":
		await _familiar_sheet("familiar-dark")
		await _first_friend()
	else:
		_session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Button"))
	await _friend_and_wild_one()
	await _party_screen()
	await _hollow()
	quit()


## A row for each cosmetic, a column for each direction and pose. Each picture is
## cut out of the running game.
func _familiar_sheet(picture: String) -> void:
	if not DrawSeldom.wants(picture):
		return
	var feature := _main.world.get_node("Familiar")
	_main.world.place_player(OPEN_GROUND + Vector2(150, 0))
	_main.world.set_player_input_enabled(false)
	await _frames(3)
	feature.set_physics_process(false)
	var familiar: AnimatedSprite2D = feature.companion
	familiar.position = OPEN_GROUND
	var sheet := Image.create(CUT.size.x * DIRECTIONS.size() * POSES.size(), CUT.size.y * ITEMS.size(), false, Image.FORMAT_RGBA8)
	for row in ITEMS.size():
		_undress()
		_session.dress(_session.familiar, ITEMS[row])
		for index in DIRECTIONS.size() * POSES.size():
			var pose := POSES[index % POSES.size()]
			familiar.play(pose[0] + DIRECTIONS[index / POSES.size()])
			familiar.pause()
			familiar.frame = pose[1]
			await _frames(2)
			var screen := await _screen()
			var feet := Vector2i(familiar.get_global_transform_with_canvas().origin.round())
			sheet.blit_rect(screen, Rect2i(feet + CUT.position, CUT.size), Vector2i(index * CUT.size.x, row * CUT.size.y))
	DrawSeldom.keep(self, sheet, _folder.path_join(picture + ".png"))
	_undress()
	feature.set_physics_process(true)
	_main.world.set_player_input_enabled(true)


func _undress() -> void:
	for point_name: StringName in _session.familiar.cosmetics.keys():
		_session.undress(_session.familiar, point_name)


## Offer food, read the EXP, accept the name, then read what can be done now.
func _first_friend() -> void:
	_main.world.place_player(Vector2(1130, 460))
	_main.world.creature_named("Mossling").start_encounter()
	await _until_menu()
	(_main.battle.menu.get_node("Offer Food") as Button).pressed.emit()
	while not _main.progress.visible:
		await process_frame
	while _main.progress.visible:
		await _press(KEY_F)
	# A box for a name takes no confirming key at first.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _press(KEY_ENTER)
	await _save("first-friend-1")
	await _press(KEY_F)
	await _save("first-friend-2")
	await _press(KEY_F)


## A dressed friend and a bare wild Mossling: first in the sanctuary, where a wild
## one is put for this picture only, then in battle.
func _friend_and_wild_one() -> void:
	var friend := _session.party[1]
	_session.dress(friend, &"bowler_hat")
	_session.dress(friend, &"green_neckerchief")
	_session.exchange(1, _session.sanctuary.size())
	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(Vector2(140, 90)), "up")
	await _frames(5)
	_main.world.set_player_input_enabled(false)
	clinic.inside.guests[0].stand_at(ClinicInside.at(Vector2(120, 60)))
	var wild := _main.world.creature_named("Mossling")
	var before := wild.position
	wild.come_back()
	wild.self_modulate.a = 1.0
	wild.position = ClinicInside.at(Vector2(160, 60)) - Vector2(0, VisibleCreature.GROUND)
	await _save("friend-and-wild-world")
	wild.position = before
	_session.exchange(1, 0)
	_session.swap_places(0, 1)
	_main.world.place_player(Vector2(1130, 460))
	wild.start_encounter()
	await _until_menu()
	await _frames(20)
	await _save("friend-and-wild-battle")
	(_main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	await _main.battle.hidden
	await _frames(3)


func _party_screen() -> void:
	_session.dress(_session.familiar, &"straw_boater")
	_session.dress(_session.familiar, &"knitted_scarf")
	await _press(KEY_P)
	await _press(KEY_D)
	await _press(KEY_W)
	await _save("party-familiar")
	await _press(KEY_F)
	await _press(KEY_D)
	await _press(KEY_F)
	await _save("party-familiar-outfit")
	await _press(KEY_F)
	await _save("party-familiar-choice")
	await _press(KEY_P)


## The glow, and the place where words used to lie behind the trees.
func _hollow() -> void:
	_session.world_state.set_fact(&"adaptation_glow", true)
	if _size == "1280":
		await _familiar_sheet("familiar-glowing")
	_session.dress(_session.familiar, &"straw_boater")
	_session.dress(_session.familiar, &"knitted_scarf")
	_main.world.place_player(Vector2(2180, 330))
	Input.action_press("move_right")
	await create_timer(0.7).timeout
	Input.action_release("move_right")
	await create_timer(1.0).timeout
	await _save("hollow")


func _until_menu() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _frames(2)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _screen() -> Image:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	return picture


func _save(picture: String) -> void:
	await _frames(3)
	await DrawSeldom.save(self, _folder.path_join("%s-%s.png" % [picture, _size]))
