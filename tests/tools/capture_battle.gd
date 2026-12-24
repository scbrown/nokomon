extends SceneTree
## Plays a wild and a rival battle through the real buttons and saves a picture
## of each state of the screen into an existing folder:
##
##     godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- wild /tmp/pictures
##     godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- rival /tmp/pictures
##
## Without a folder, --write-movie film.avi --fixed-fps 20 makes a recording.

## A viewer of the recording needs time to see what is chosen; a picture does not.
var _reading_seconds := 0.9
var _folder := ""
var _main: Main
var _screen: BattleScreen


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[1] if args.size() > 1 else ""
	if not _folder.is_empty():
		_reading_seconds = 0.0
		Engine.time_scale = 3.0
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	if args[0] == "wild":
		await _wild_battle()
	else:
		await _rival_battle()
	quit()


## Refused food, a switch, a healing move, a faint, and at last a friend.
func _wild_battle() -> void:
	var button := _creature(&"mossling", 5, "Button")
	button.wear(&"green_neckerchief")
	button.wear(&"copper_goggles")
	_party([_creature(&"ampust", 5, "Pip", 12), button, _creature(&"brackenewt", 6, "Puddle")])
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	await _until_menu()
	await _save("1-commands")
	await _press("Offer Food")
	await _seconds(0.5)
	await _save("2-food-refused")
	await _until_menu()
	await _press("Techniques")
	await _save("3-techniques")
	await _press("Wraith Pounce")
	await _until_event(&"damage")
	await _save("4-hit")
	await _until_menu()
	await _save("5-who-comes-next")
	await _press("Party1")
	await _until_menu()
	await _press("Instinct")
	await _until_event(&"heal")
	await _save("6-healing")
	await _until_menu()
	await _press("Switch")
	await _save("7-switch")
	await _press("Party2")
	await _until_menu()
	await _press("Offer Food")
	await _seconds(2.0)
	await _save("8-befriended")
	while _screen.visible:
		await process_frame
	await _seconds(2.5)


## Six against three, with grown creatures, statuses and stages on both sides.
func _rival_battle() -> void:
	var party: Array[CreatureInstance] = [
		_creature(&"mirewarden", 12, "Old Puddle"), _creature(&"kilnvole", 11, "Ember", 20),
		_creature(&"srmimilghel", 9, "Surveyor"), _creature(&"ampust", 9, "Pip", 40),
		_creature(&"mossbarrow", 10, "Button", 99), _creature(&"gloamoth", 8, "Lantern", 10),
	]
	party[1].status = &"scorched"
	party[4].wear(&"copper_goggles")
	_party(party)
	var rivals: Array[CreatureInstance] = [
		_creature(&"mossbarrow", 9, "", 52), _creature(&"ampust", 9), _creature(&"gloamoth", 9)
	]
	rivals[0].status = &"drowsy"
	_main.world.battle(rivals, BattleState.Kind.RIVAL)
	await _until_menu()
	await _save("9-rival-will-miss-its-turn")
	await _press("Switch")
	await _save("10-six")
	await _press("Party2")
	await _until_menu()
	await _press("Instinct")
	await _until_menu()
	await _save("11-rooted")
	while _screen._names[1].contains("Mossbarrow"):
		if not _screen.state.needs_replacement():
			await _press("Techniques")
		_first_button().pressed.emit()
		await _until_menu()
	await _save("12-ampust")


func _first_button() -> BattleButton:
	for child in _screen.menu.get_children():
		if child is BattleButton and not child.disabled:
			return child
	return null


func _party(party: Array[CreatureInstance]) -> void:
	_main.session.party.assign(party)


func _creature(id: StringName, level: int, given_name := "", lost := 0) -> CreatureInstance:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), level, given_name)
	creature.receive_damage(lost)
	return creature


## Move the focus there, give the viewer time to see it, and press.
func _press(id: String) -> void:
	var button := _screen.menu.get_node(id) as BattleButton
	await _seconds(_reading_seconds)
	button.grab_focus()
	await _seconds(_reading_seconds / 2)
	button.pressed.emit()
	await process_frame


func _until_menu() -> void:
	while _screen.visible and _screen.menu.get_child_count() == 0:
		# A refusal waits for a key.
		_screen._skips = _screen._skips or _screen._sign.text.contains("GO ON")
		await process_frame


func _until_event(kind: StringName) -> void:
	var words: String = {&"damage": "loses", &"heal": "recovers"}[kind]
	while not _screen._label_of(_screen._message).text.contains(words):
		await process_frame
	if kind == &"damage":
		while _screen.actors[1].portrait.modulate == Color.WHITE:
			await process_frame
	else:
		while not _screen.actors[0]._effect.visible:
			await process_frame
		await _seconds(0.12)


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	if _folder.is_empty():
		return
	# The picture is of this very moment.
	paused = true
	for frame in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
	paused = false
