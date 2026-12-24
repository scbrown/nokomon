extends SceneTree
## Plays the lesson at the old graves, the way over the fen and everybody who can be seen
## in the valley, with a temporary save, and saves a picture of each stage.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_spirits.gd -- <folder> <part> [frames folder]
##
## The parts are lesson, over, valley, town, pool, looks and upright, and can run side by side. With a
## second folder it also saves every eighth frame of the lesson or the way over, for a
## recording. Nothing is drawn between the pictures, so that it is quick without a
## graphics card.

const Fen := preload("res://src/world/features/fen.gd")
const FRAME_EVERY := 8
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]
const DUSK := 372.0
const NIGHT := 610.0

var _folder: String
var _frames := ""
var _records := false
var _frame := 0
var _saves: DirAccess
var _main: Main
var _familiar: WorldFeature
var _fen: WorldFeature
var _spirits: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 2:
		_frames = OS.get_cmdline_user_args()[2]
	_saves = DirAccess.create_temp("nokomon_capture_spirits")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	# The familiar is named already, so there is no opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	var part := OS.get_cmdline_user_args()[1]
	if part != "lesson":
		for fact: StringName in [Fen.FOUND, Familiar.REVEAL_FACT, &"spirit_seen_young", Fen.STONE_LAID, Familiar.GLOW_FACT]:
			facts.set_fact(fact, true)
	if part in [WaterDecision.TOWN, WaterDecision.POOL]:
		# Decided long ago, so there is no closing scene.
		facts.set_fact(WaterDecision.FACT, part)
		facts.set_fact(&"pool_snags_cleared", 3)
		for fact: StringName in [&"guardian_calmed", &"rival_beaten", &"brackenewt_joined"]:
			facts.set_fact(fact, true)
	if part == "looks":
		facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_familiar = _main.world.get_node("Familiar")
	_fen = _main.world.get_node("Fen")
	_spirits = _main.world.get_node("Spirits")
	RenderingServer.render_loop_enabled = false
	physics_frame.connect(_record)
	match part:
		"lesson":
			await _lesson()
		"over":
			await _over()
		"valley":
			await _valley()
		"town":
			await _see(DUSK, SpiritSights.AT_MILL + Vector2(-60, 126), "23-with-the-water")
		"pool":
			await _see(NIGHT, SpiritSights.AT_POOL + Vector2(-150, 40), "24-home-again")
		"looks":
			await _looks()
		"upright":
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(390, 800)
			await _upright()
	_saves = null
	quit()


func _lesson() -> void:
	_at_time(1, 200)
	_stand_at(FenInside.DOOR + Vector2(0, 90), "up")
	# The hint at the top goes away, and nobody comes by meanwhile.
	_main.world._wild.set_physics_process(false)
	await _wait(8.0)
	_main.world._wild.set_physics_process(true)
	await _save("00-a-gap-in-the-trees")
	await _go_in()
	await _save("01-six-stones")
	await _talk()
	await _until(func() -> bool: return _fen._count == 2 and _fen._sat > 0.3)
	await _save("02-it-counts")
	await _walk_to(FenInside.at(Vector2(268, 418)))
	_records = true
	await _until(func() -> bool: return _fen._still > 1.0)
	await _save("03-seven")
	await _until(func() -> bool: return _fen._still > 2.7)
	await _save("04-there-is-somebody")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("05-the-seventh")
	await _talk()
	_records = false
	await _press(KEY_F)
	await _save("06-a-stone-small-enough")
	await _press(KEY_DOWN)
	await _press(KEY_F)
	await _talk()
	await _wait(0.6)
	await _save("07-laid")


func _over() -> void:
	_at_time(1, DUSK)
	await _go_in()
	await _walk_to(FenInside.at(Vector2(268, 372)))
	await _wait(1.4)
	await _save("08-at-dusk")
	await _walk_to(FenInside.at(Vector2(300, 366)))
	await _until(func() -> bool: return _main.dialogue.visible)
	await _talk()
	_records = true
	await _follow(FenWalk.Bank.FAR, 170.0)
	await _save("09-only-where-she-walked")
	_at_time(1, NIGHT)
	await _follow(FenWalk.Bank.FAR, 330.0)
	await _save("10-by-night")
	await _follow(FenWalk.Bank.FAR)
	await _talk()
	_records = false
	await _walk_to(FenInside.at(Vector2(306, 84)))
	await _until(func() -> bool: return _fen._lead_place == FenInside.HOLLOW and _fen._young_place == FenInside.SMALL_HOLLOW)
	await _save("11-both-hollows")
	_at_time(2, 200)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("12-four-rows-of-ten")
	await _talk()
	await _wait(0.5)
	await _save("13-by-day-over-there")
	await _walk_to(FenInside.at(Vector2(250, 96)))
	await _follow(FenWalk.Bank.NEAR, 0.0, 200.0)
	await _save("14-she-brings-everybody-back")


func _valley() -> void:
	await _see(DUSK, SpiritSights.AT_MILL + Vector2(-60, 126), "20-the-dry-race")
	await _see(5.0, SpiritSights.AT_ENGINE + Vector2(150, 75), "21-before-the-engine")
	_main.session.world_state.set_fact(FarmsLayout.FOUND, true)
	await _see(DUSK, FarmsLayout.at(SpiritSights.AT_FENCE) + Vector2(-60, 96), "22-the-one-too-many")


func _see(seconds: float, place: Vector2, picture: String) -> void:
	_at_time(1, 200)
	_stand_at(place, "up")
	await _wait(2.0)
	await _save(picture + "-by-day")
	_at_time(1, seconds)
	await _until(func() -> bool: return _main.dialogue.visible)
	await _save(picture + "-told")
	await _talk()
	await _wait(0.2)
	await _save(picture)


## The journal, empty and full, and the party screen.
func _looks() -> void:
	var facts := _main.session.world_state
	facts.set_fact(&"spirit_seen_young", false)
	await _show_last_page("30-journal-before")
	facts.set_fact(Fen.CROSSED, true)
	for spirit in ContentCatalog.spirits():
		_main.session.journal.note_spirit(spirit.id)
		if spirit.sort_order == 30:
			await _show_last_page("31-journal-three")
	await _show_last_page("32-journal-all")
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	await _save("33-party-screen")
	_main.party_screen.hide()


func _show_last_page(picture: String) -> void:
	_main.journal._page = _main.journal.page_count() - 1
	_main.journal.open()
	await _wait(0.3)
	await _save(picture)
	_main.journal.hide()
	_main._update_player_input()


func _upright() -> void:
	_at_time(1, DUSK)
	await _go_in()
	await _wait(0.5)
	await _save("40-upright-graves")
	await _walk_to(FenInside.at(Vector2(300, 366)))
	await _until(func() -> bool: return _main.dialogue.visible)
	await _save("41-upright-she-comes")
	await _talk()
	await _follow(FenWalk.Bank.FAR, 200.0)
	await _save("42-upright-on-the-fen")


func _go_in() -> void:
	_stand_at(FenInside.DOOR + Vector2(0, 12), "up")
	Input.action_press("move_up")
	await _until(func() -> bool: return _fen._is_inside)
	Input.action_release("move_up")
	await _wait(0.5)


## Behind the first in the row, until she is between these two parts of her way or it is over.
func _follow(bank: FenWalk.Bank, at_least := INF, at_most := -1.0) -> void:
	var walk: FenWalk = _fen._fen.walk
	for step in 3600:
		var place := _main.world.player.position
		var is_over := FenInside.bank_at(place) == bank and not walk.is_under_way
		if is_over or walk.is_under_way and (walk.walked >= at_least or walk.walked <= at_most) and at_least != 0.0 or at_least == 0.0 and walk.walked <= at_most:
			break
		var on_way := FenWalk.nearest(FenInside.inside(place))
		_go_towards(FenInside.at(FenWalk.place_at(on_way + (14.0 if bank == FenWalk.Bank.FAR else -14.0))), 4.0)
		await physics_frame
	_go_towards(_main.world.player.position, 4.0)
	await _wait(0.1)


func _record() -> void:
	if _frames.is_empty() or not _records:
		return
	_frame += 1
	# The picture of this step is there at the beginning of the next.
	RenderingServer.render_loop_enabled = _frame % FRAME_EVERY == FRAME_EVERY - 1
	if _frame % FRAME_EVERY == 0:
		var picture := root.get_texture().get_image()
		picture.resize(640, 360, Image.INTERPOLATE_NEAREST)
		picture.save_png(_frames.path_join("%04d.png" % (_frame / FRAME_EVERY)))


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


func _stand_at(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


func _walk_to(place: Vector2) -> void:
	for step in 900:
		if place.distance_to(_main.world.player.position) < 8.0:
			break
		_go_towards(place, 4.0)
		await physics_frame
	_go_towards(_main.world.player.position, 4.0)
	await physics_frame


## Hold the keys that lead there, or none within `near`.
func _go_towards(place: Vector2, near: float) -> void:
	var way := place - _main.world.player.position
	for action in WALKS:
		Input.action_release(action)
	if absf(way.x) > near:
		Input.action_press("move_right" if way.x > 0.0 else "move_left")
	if absf(way.y) > near:
		Input.action_press("move_down" if way.y > 0.0 else "move_up")


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)
		if _records:
			await _wait(1.0)


func _until(reached: Callable) -> void:
	for frame in 3600:
		if reached.call():
			return
		await physics_frame
	push_error("this never came: %s" % reached)
	quit(1)


func _wait(seconds: float) -> void:
	for frame in int(seconds * 60):
		await physics_frame


func _save(picture: String) -> void:
	await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
	RenderingServer.render_loop_enabled = false


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
