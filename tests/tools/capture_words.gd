extends SceneTree
## Pictures of the words that help somebody who does not know the game: the first
## friend's entrance, every line of the guide, the signpost, the letter, the doctor,
## the porter and the friends in the sanctuary. All in the running game.
##
##     godot --path . --script res://tests/tools/capture_words.gd -- <folder>

const FAMILIAR_NAME := "Soot"
## The step, the facts and the number of friends that lead to it, and where. Then, where
## it matters, their level and health.
const STEPS: Array[Array] = [
	["first-friend", {}, 1, Vector2(700, 500)],
	["two-fit", {"befriended_mossling": true}, 1, Vector2(700, 700)],
	["pool", {}, 2, Vector2(1400, 620)],
	["lesson", {"brackenewt_joined": true, "pool_snags_cleared": 3}, 2, Vector2(1450, 580)],
	["friend-cindervole", {"adaptation_glow": true}, 2, Vector2(1130, 620)],
	["friend-srmimilghel", {"befriended_cindervole": true}, 2, Vector2(1150, 500)],
	["friend-gloamoth", {"befriended_srmimilghel": true}, 2, Vector2(1450, 580)],
	["practice", {"befriended_gloamoth": true}, 2, Vector2(1100, 560)],
	["rest", {}, 2, Vector2(700, 640), 16, 1],
	["rival", {}, 2, Vector2(920, 500), 16],
	["hollow", {"rival_beaten": true}, 2, Vector2(1840, 510), 16],
	["sluice", {"guardian_calmed": true}, 2, Vector2(2400, 510)],
	["burrow", {"water_goes_to": "pool"}, 2, Vector2(900, 620)],
	["stump", {"burrow_stones_cleared": 2, "adaptation_burrow": true}, 2, Vector2(1300, 400)],
	["free-play", {"tunnel_open": true, "den_found": true}, 2, Vector2(820, 640)],
]

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	await _opening()
	await _talks()
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		_start({"familiar_name": FAMILIAR_NAME, "water_goes_to": goes_to}, 1)
		await _read("porter-water-to-" + goes_to, Vector2(840, 585))
		_main.free()
	await _lesson_without_moth()
	for step in STEPS:
		await _hint(step)
	quit()


func _opening() -> void:
	_start({}, 1)
	for line in 3:
		await _press(KEY_F)
	await create_timer(0.8).timeout
	for letter in FAMILIAR_NAME:
		await _press(OS.find_keycode_from_string(letter.to_upper()), letter)
	await _press(KEY_ENTER)
	await _press(KEY_F)
	for line in 3:
		await _save("ampust-%d" % (line + 1))
		await _press(KEY_F)
	await create_timer(1.0).timeout
	await _save("ampust-4-then-play")
	_main.free()


func _talks() -> void:
	_start({"familiar_name": FAMILIAR_NAME}, 1)
	await _read("signpost", Vector2(1029, 465))
	await _read("porter", Vector2(840, 585))
	await _read("boater", Vector2(890, 480))
	_main.world.place_player(Vector2(1890, 510))
	Input.action_press("move_right")
	await create_timer(0.5).timeout
	Input.action_release("move_right")
	await _read_on("dark-entrance")
	await _read("familiar-at-the-hollow", Vector2(1850, 520), true)
	await _read("familiar-in-the-grove", Vector2(1700, 500), true)

	_main._open_inventory()
	_main.inventory._on_category_pressed(InventoryItemDefinition.Category.KEY_ITEMS)
	for index in _main.inventory._visible_entries.size():
		if _main.inventory._visible_entries[index].definition.id == ItemUse.LETTER:
			_main.inventory._select_entry(index, true)
	await _save("letter-0-satchel")
	_main.inventory._action_button.pressed.emit()
	await _read_on("letter")
	_main._close_inventory()

	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(Vector2(218, 276)), "right")
	await create_timer(0.3).timeout
	await _press(KEY_F)
	await _read_on("doctor")

	for species: StringName in [&"mossling", &"brackenewt", &"gloamoth", &"lambcap", &"cindervole", &"gloamoth"]:
		_main.session.sanctuary.append(CreatureInstance.new(ContentCatalog.creature(species), 5))
	_main.session.friends_changed.emit()
	clinic._put_player(ClinicInside.at(ClinicInside.BY_BACK_STEP), "up")
	await create_timer(0.3).timeout
	var guests: Array[ClinicGuest] = clinic.inside.guests
	for index in guests.size():
		_main.world.player.position = guests[index].feet() + Vector2(0, 24)
		clinic._greet(guests[index])
		await create_timer(0.3).timeout
		await _read_on("sanctuary-%d" % index)
	_main.free()


func _lesson_without_moth() -> void:
	_start({"familiar_name": FAMILIAR_NAME}, 2)
	for creature in _main.world._creatures:
		if creature.creature_id() == &"gloamoth":
			creature.leave(999.0)
	_main.world.place_player(Vector2(1650, 480))
	await create_timer(4.6).timeout
	await _read_on("lesson-without-moth")
	_main.free()


## The line at the top of the world, as it comes up there.
func _hint(step: Array) -> void:
	var facts: Dictionary = {"familiar_name": FAMILIAR_NAME}
	for earlier in STEPS.slice(0, STEPS.find(step) + 1):
		facts.merge(earlier[1])
	_start(facts, step[2])
	for creature: CreatureInstance in _main.session.party if step.size() > 4 else []:
		var index := _main.session.party.find(creature)
		_main.session.party[index] = CreatureInstance.new(creature.definition, step[4])
		if step.size() > 5:
			_main.session.party[index].current_hp = step[5]
	_main.world.place_player(step[3])
	# News for the Field Journal may come first. Nobody has to see that drawn.
	var hint := StoryGuide.line(_main.session.party, _main.session.world_state)
	Engine.time_scale = 4.0
	RenderingServer.render_loop_enabled = false
	while _main.notice.text != hint:
		await process_frame
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 1.0
	await _save("hint-" + step[0])
	_main.free()


func _start(facts: Dictionary, friends: int) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	for key: String in facts:
		_main.session.world_state.set_fact(StringName(key), facts[key])
	root.add_child(_main)
	for index in friends - 1:
		_main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4))


## Everything that somebody says at a place, or the familiar beside the player.
func _read(picture: String, place: Vector2, familiar := false) -> void:
	_main.world.place_player(place)
	await create_timer(0.5).timeout
	if familiar:
		var feature := _main.world.get_node("Familiar")
		_main.dialogue.say(FAMILIAR_NAME, [feature.line_at(place).replace("{name}", FAMILIAR_NAME)])
	else:
		_main.world.try_interact()
	await _read_on(picture)


func _read_on(picture: String) -> void:
	var line := 0
	await _frames()
	while _main.dialogue.visible:
		line += 1
		await _save("%s-%d" % [picture, line])
		await _press(KEY_F)


func _save(picture: String) -> void:
	await _frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await _frames()


func _frames() -> void:
	await process_frame
	await process_frame
