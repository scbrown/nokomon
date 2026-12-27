extends SceneTree
## Plays the main scene with a temporary save: a new game, the familiar's name,
## following, the Hollow closed, the lesson, the Hollow open, and a restart.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const IN_FERNS := Vector2(1650, 480)
const ENTRANCE := Vector2(1880, 510)

var failures := 0
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_familiar_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _opening()
	await _following()
	await _hollow_closed()
	await _lesson()
	await _hollow_open()
	await _old_save()
	_folder = null
	print("familiar: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _opening() -> void:
	var main := await _start()
	var familiar := main.world.get_node("Familiar")
	_expect(main.dialogue.visible, "a new game opens with the scene")
	_expect(familiar.companion.position.distance_to(familiar.LOCOMOTIVE_PLACE) < 120, "it waits at the locomotive")
	var start := main.world.player.position
	Input.action_press("move_left")
	await _physics(20)
	Input.action_release("move_left")
	_expect(main.world.player.position == start, "the player stands still in the scene")
	var presses := 0
	var said := ""
	while _naming(main) == null and presses < 6:
		said += main.dialogue._message.text + " "
		await _press(KEY_F)
		presses += 1
	_expect(presses == 4, "the scene is four lines long: %d" % presses)
	# Whoever is given EXP after the first friend has been named before.
	var first_friend: String = main.session.party[0].nickname
	_expect(said.contains("Your friend %s has walked with you from the start" % first_friend), "the scene names Ampust: %s" % said)
	var naming := _naming(main)
	if naming == null:
		return
	_expect(naming._name == "Wick", "Wick is suggested")
	# At first it takes no confirming key, see tests/test_reader_pace.gd.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	_expect(not FileAccess.file_exists(_path), "nothing is saved before it has a name")
	await _press(KEY_D, "d")
	_expect(naming._name == "Wick", "walking right after the train keeps Wick")
	await _press(KEY_TAB)
	await _press(KEY_BACKSPACE)
	_expect(not main.inventory.visible, "the satchel stays closed")
	await _press(KEY_ENTER)
	_expect(naming.visible, "an empty name is refused")
	for letter in "Fig":
		await _press(OS.find_keycode_from_string(letter.to_upper()), letter)
	await _press(KEY_ENTER)
	_expect(_naming(main) == null, "the naming box is gone")
	_expect(main.session.world_state.get_fact(&"familiar_name") == "Fig", "its name is Fig")
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Fig", "Fig is introduced by name")
	await _press(KEY_F)
	_expect(not main.dialogue.visible and main.world.player.input_enabled, "then the player may walk")
	# The key that has just been explained means Fig, and not what lies about there.
	await _press(KEY_F)
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Fig", "the first try finds Fig: %s" % main.dialogue._speaker.text)
	await _press(KEY_F)
	# On the other side stands the friend who battles for the player, for whoever greets it.
	var first := main.world.get_node("FirstFriend")
	var ampust: ClinicGuest = first.get_node("Guest")
	_expect(ampust.friend == main.session.party[0] and ampust.creature_texture == ampust.friend.definition.battle_texture, "the first friend is there")
	main.world.player.face("right")
	_expect(main.world.mark_place() == ampust.mark_place(), "the mark hangs over it")
	await _press(KEY_F)
	var words := ""
	for line in familiar.FIRST_FRIEND.size():
		_expect(main.dialogue.visible and main.dialogue._speaker.text == "Ampust", "Ampust is introduced by name")
		words += main.dialogue._message.text + " "
		await _press(KEY_F)
	for word: String in ["locust", "friend", "comes along", "battle"]:
		_expect(words.contains(word), "who it is and why it comes: '%s' in %s" % [word, words])
	_expect(not words.contains("%"), "no gaps: " + words)
	_expect(not main.dialogue.visible and main.world.player.input_enabled, "and the player walks on")
	await _physics(60)
	_expect(not first.has_node("Guest"), "and it is out of sight, like all of the party")
	main.free()


func _following() -> void:
	var main := await _start()
	_expect(not main.dialogue.visible, "no second opening scene")
	var familiar := main.world.get_node("Familiar")
	var player := main.world.player
	_expect(familiar.given_name() == "Fig", "the name is kept")
	_expect(familiar.companion.position.distance_to(player.position) < 80, "it starts beside the player")
	_expect(familiar.companion.sprite_frames == Familiar.frames_of(""), "it does not glow yet")

	# It wears what the player gives it, and the picture follows at once.
	await _settle()
	var drawn := [0]
	familiar._outfit.draw.connect(func() -> void: drawn[0] += 1)
	main.session.dress(main.session.familiar, &"copper_goggles")
	await _settle()
	_expect(drawn[0] > 0, "its outfit is drawn anew")
	main.session.save()

	# The burrow in the meadow would call it away; test_burrow.gd looks at that.
	main.world.get_node("Burrow").set_physics_process(false)
	# It sets off after the player, follows round a corner and rests.
	var before: Vector2 = familiar.companion.position
	main.world.place_player(before + Vector2(51, 0))
	Input.action_press("move_right")
	await _physics(4)
	_expect(familiar.companion.position == before, "it does not start at once")
	await _physics(86)
	_expect(String(familiar.companion.animation) == "walk_right", "it walks: %s" % familiar.companion.animation)
	var gap: float = familiar.companion.position.distance_to(player.position)
	_expect(gap > familiar.REST_GAP and gap < 130.0, "a little behind: %s" % gap)
	Input.action_release("move_right")
	Input.action_press("move_down")
	await _physics(60)
	Input.action_release("move_down")
	await _physics(200)
	gap = familiar.companion.position.distance_to(player.position)
	_expect(gap < familiar.REST_GAP + 2.0 and gap > 30.0, "it stops beside the player: %s" % gap)
	_expect(String(familiar.companion.animation) == "rest_down", "and rests: %s" % familiar.companion.animation)

	# It answers when the player turns to it, and is never in the way.
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "it does not answer behind the player's back")
	Input.action_press("move_up")
	await _physics(2)
	Input.action_release("move_up")
	await _physics(2)
	await _press(KEY_F)
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Fig", "it answers when faced")
	_expect(main.dialogue._message.text.contains("Fig") and not main.dialogue._message.text.contains("{"), "with its name")
	await _press(KEY_F)
	var through: Vector2 = player.position
	Input.action_press("move_up")
	await _physics(40)
	Input.action_release("move_up")
	_expect(through.y - player.position.y > 135.0, "the player walks through it: %s" % (through.y - player.position.y))

	# Creatures get the key before it does.
	var mossling := main.world.creature_named("Mossling")
	main.world.place_player(mossling.position + Vector2(0, 40))
	await _physics(4)
	familiar.companion.position = player.position + Vector2(0, -30)
	player._facing = "up"
	_expect(familiar._player_faces_it(player.position), "it stands in front of the creature")
	await _press(KEY_F)
	_expect(main.battle.visible and not main.dialogue.visible, "the creature gets the key")
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	await main.battle.hidden
	await process_frame

	# Beside water it waits on the bank.
	main.world.place_player(Vector2(1803, 687))
	await _physics(4)
	_expect(familiar.companion.position.x > player.position.x + 30, "it does not wait in the pool: %s" % familiar.companion.position)

	# Its lines fit the place.
	var lines := {}
	for place: Vector2 in [
		Vector2(430, 200), Vector2(270, 500), Vector2(634, 800), Vector2(1000, 500), Vector2(1300, 600),
		Vector2(1650, 460), Vector2(1700, 700), Vector2(1880, 500), Vector2(2300, 500),
	]:
		lines[familiar.line_at(place)] = true
	_expect(lines.size() == 9, "nine places, %d lines" % lines.size())
	main.free()


func _hollow_closed() -> void:
	var main := await _start()
	var player := main.world.player
	main.world.place_player(ENTRANCE)
	Input.action_press("move_right")
	await _physics(30)
	_expect(player.position.x < ExplorationWorld.HOLLOW_X, "the dark stops the player: %s" % player.position)
	_expect(main.dialogue.visible, "with a line")
	var hint := main.dialogue._message.text
	await _press(KEY_F)
	hint += main.dialogue._message.text
	await _press(KEY_F)
	_expect(hint.contains("light"), "that hints at light: %s" % hint)
	await _physics(30)
	_expect(not main.dialogue.visible, "the line does not come back at once")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _physics(30)
	Input.action_release("move_left")
	Input.action_press("move_right")
	await _physics(60)
	Input.action_release("move_right")
	_expect(main.dialogue.visible and player.position.x < ExplorationWorld.HOLLOW_X, "but on the next try")
	_expect(main.world.get_node("HollowDark")._radius == 0.0, "nothing is lit")
	main.free()


func _lesson() -> void:
	var main := await _start()
	var familiar := main.world.get_node("Familiar")
	main.world.place_player(IN_FERNS + Vector2(0, 90))
	await _physics(int(familiar.WATCH_TIME * 60) + 20)
	_expect(not familiar.glows() and familiar._watched == 0.0, "nothing to learn outside the ferns")

	# The place is where the ferns stand, and a little more. A step from it is among them as
	# they are drawn.
	var drawn := Rect2()
	var near: Rect2 = familiar.FERNS.grow_individual(familiar.STEP, familiar.STEP, familiar.STEP, 0.0)
	for sprite: Sprite2D in familiar.find_children("*", "Sprite2D", false, false):
		if sprite.texture in [familiar.TALL_FERN, familiar.LOW_FERN]:
			var leaves := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
			var ground := Rect2(leaves.position.x, sprite.position.y, leaves.size.x, 0.0)
			drawn = ground if drawn.size.x == 0.0 else drawn.merge(ground)
			_expect(familiar.FERNS.encloses(ground), "the fern at %s stands in the place" % sprite.position)
			_expect(near.encloses(leaves), "and a step from it is among its leaves")
	_expect(familiar.FERNS.encloses(drawn) and familiar.FERNS.size > drawn.size, "the place is larger than the drawn ferns")
	var moth_home := ContentCatalog.spawn(&"gloamoth").home
	# Within a step of it the lesson begins at once, and no moth hunts there.
	near = near.grow(-3.0)
	for place: Vector2 in [
		Vector2(near.get_center().x, near.position.y), Vector2(near.position.x, near.get_center().y),
		Vector2(near.end.x, near.get_center().y), Vector2(1637, 399),
	]:
		main.world.place_player(place)
		await _physics(3)
		_expect(familiar._said().begins_with("Keep still"), "a step from the ferns at %s it says keep still: '%s'" % [place, familiar._said()])
		_expect(not moth_home.has_point(place), "and the moth does not hunt at %s" % place)
		main.world.place_player(IN_FERNS + Vector2(0, 90))
		await _physics(3)
	main.world.place_player(Vector2(near.get_center().x, near.position.y - familiar.STEP))
	await _physics(3)
	_expect(familiar._said().is_empty(), "two steps away it does not")

	main.world.place_player(IN_FERNS)
	await _physics(120)
	_expect(familiar._watched > 1.0, "the player watches")
	Input.action_press("move_left")
	await _physics(3)
	Input.action_release("move_left")
	_expect(familiar._watched == 0.0 and familiar._broken_off > 0.0, "moving breaks it off, and the game says so")
	_expect(not familiar.glows(), "nothing learned yet")

	# An open satchel holds the lesson without breaking it off.
	await _physics(60)
	await _press(KEY_TAB)
	var held: float = familiar._watched
	await _physics(60)
	_expect(held > 0.0 and familiar._watched == held, "the lesson waits for the satchel")
	await _press(KEY_TAB)
	await _physics(int(familiar.WATCH_TIME * 60))
	_expect(familiar.glows(), "standing still teaches it to glow")
	_expect(familiar.companion.sprite_frames == Familiar.frames_of("_glow"), "and it shows")
	_expect(main.dialogue.visible, "the game says so")
	_expect(main.dialogue._message.text.contains("folds its wings"), "with the moth that is there")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.world.get_fact(&"adaptation_glow") == true, "the glow is saved")
	await _press(KEY_F)
	await _press(KEY_F)
	_expect(main.dialogue._message.text == familiar.LIGHT_TO_WALK_BY, "the storyteller has the last word: %s" % main.dialogue._message.text)
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "three lines")

	# Nobody has to be in the grove, and then nobody is spoken of who is not there.
	for creature in main.world._creatures:
		if creature.creature_id() == &"gloamoth":
			creature.leave(999.0)
	main.session.world_state.set_fact(&"adaptation_glow", false)
	await _physics(int(familiar.WATCH_TIME * 60) + 20)
	_expect(familiar.glows() and main.dialogue.visible, "the lesson works without a moth")
	_expect(not main.dialogue._message.text.contains("folds its wings"), "and says so: " + main.dialogue._message.text)
	await _press(KEY_F)
	await _press(KEY_F)
	main.free()


func _hollow_open() -> void:
	var main := await _start()
	var familiar := main.world.get_node("Familiar")
	var hollow := main.world.get_node("HollowDark")
	var player := main.world.player
	_expect(familiar.companion.sprite_frames == Familiar.frames_of("_glow"), "it still glows after a restart")
	_expect(main.session.familiar.cosmetics == {&"head": &"copper_goggles"}, "and still wears the goggles")
	_expect(hollow.find_children("*", "Label", true, false).is_empty(), "no words lie in the Hollow")
	main.world.place_player(ENTRANCE)
	Input.action_press("move_right")
	await _physics(90)
	Input.action_release("move_right")
	_expect(not main.dialogue.visible and player.position.x > 2050, "the way is open: %s" % player.position)
	_expect(hollow._radius == hollow.RADIUS, "the circle is lit")
	var light: Vector2 = hollow._lit_material.get_shader_parameter("light")
	_expect(light.distance_to(player.position) < 70.0, "around them: %s" % light)
	await _physics(120)
	_expect(familiar.companion.position.x > ExplorationWorld.HOLLOW_X, "the familiar comes too")

	# Only the entrance is open.
	for y: float in [200.0, 390.0, 630.0, 900.0]:
		main.world.place_player(Vector2(1900, y))
		Input.action_press("move_right")
		await _physics(30)
		Input.action_release("move_right")
		_expect(player.position.x < ExplorationWorld.HOLLOW_X, "trees close the edge at y %d" % y)
	main.world.place_player(Vector2(2100, 500))
	main.session.save()
	main.free()

	main = await _start()
	_expect(main.world.player.position == Vector2(2100, 500) and not main.dialogue.visible, "the game goes on in the Hollow")
	_expect(main.world.get_node("HollowDark")._radius > 0.0, "with light")
	main.free()


## A save from before the familiar: the default name and no opening scene.
func _old_save() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/save_v1.json")
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var main := await _start()
	_expect(not main.dialogue.visible and main.world.player.input_enabled, "an old save has no opening scene")
	_expect(main.session.world_state.get_fact(&"familiar_name") == "Wick", "and the default name")
	_expect(main.session.familiar.cosmetics.is_empty(), "it wears nothing yet")
	_expect(main.session.save(), "it saves")
	_expect(SaveStore.new(_path).load_save().world.get_fact(&"familiar_name") == "Wick", "with the name")

	# Someone who saved in the Hollow when it was open can always walk out.
	main.world.place_player(Vector2(1990, 500))
	Input.action_press("move_left")
	await _physics(40)
	Input.action_release("move_left")
	_expect(main.world.player.position.x < ExplorationWorld.HOLLOW_X, "nobody is locked in")
	main.free()


func _naming(main: Main) -> NamingBox:
	for child in main.get_node("Interface").get_children():
		if child is NamingBox and child.visible:
			return child
	return null


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	return main


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
