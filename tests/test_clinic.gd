extends SceneTree
## Plays the main scene with a temporary save: faint, wake in the clinic healed,
## restart, still healed. Also visits the doctor and opens the satchel by key.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const DOOR := ExplorationWorld.CLINIC_DOOR
## Beside the doctor, in the room's own source pixels.
const BY_DOCTOR := Vector2(218, 276)

var failures := 0
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_clinic_test")
	_path = _folder.get_current_dir().path_join("save.json")
	var main := await _start()
	var lead: CreatureInstance = main.session.party[0]
	var friend := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3)
	main.session.add_friend(friend)
	friend.receive_damage(5)

	# Lose a battle: one hit is enough, and the instinct does no damage.
	lead.current_hp = 1
	main.world.place_player(main.world.creature_named("Gloamoth").feet() + Vector2(0, 6))
	await _physics(4)
	await _press(KEY_F)
	_expect(main.battle.visible, "the interact key starts the encounter")
	friend.receive_damage(999)
	while main.battle.visible:
		if main.battle.menu.get_child_count() > 0:
			await _choose(main, "Instinct")
		await process_frame
	await _settle()
	_expect(main.world.player.position == ClinicInside.at(ClinicInside.BEDSIDE), "the party wakes in the clinic: %s" % main.world.player.position)
	_expect(lead.current_hp == lead.max_hp() and friend.current_hp == friend.max_hp(), "everyone is healed")
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Doctor", "the doctor explains")
	_expect(not main.world.player.input_enabled, "the player stands still while talking")
	await _press(KEY_TAB)
	_expect(not main.inventory.visible, "the satchel stays closed while talking")
	await _press(KEY_F)
	await _press(KEY_F)
	_expect(not main.dialogue.visible and main.world.player.input_enabled, "then the player may walk")
	main.free()

	main = await _start()
	_expect(main.world.player.position == DOOR, "at the clinic door after a restart")
	_expect(main.session.party.size() == 2 and not main.session.needs_care(), "still healed after a restart")

	# The doctor has written a letter, and speaks of it once.
	var clinic := main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(BY_DOCTOR), "up")
	await _physics(4)
	await _press(KEY_F)
	_expect(main.dialogue._message.text == clinic.LETTER_LINES[0], "the letter: " + main.dialogue._message.text)
	_expect(SaveStore.new(_path).load_save().world.get_fact(clinic.LETTER_CAME) == true, "that is saved")
	for line in clinic.LETTER_LINES.size() + 1:
		_expect(main.dialogue.visible, "and then how the party is")
		await _press(KEY_F)
	_expect(not main.dialogue.visible, "that is all")

	# A healthy party gets another line and changes nothing.
	await _moment()
	DirAccess.remove_absolute(_path)
	await _press(KEY_F)
	_expect(not clinic.LETTER_LINES.has(main.dialogue._message.text), "not a second time")
	var healthy_line: String = main.dialogue._message.text
	_expect(main.dialogue.visible, "the doctor answers")
	_expect(not FileAccess.file_exists(_path), "nothing to save")
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "the closing key does not talk again")

	# A hurt party is healed and saved, for free.
	main.session.party[1].receive_damage(999)
	var satchel_before := _satchel(main)
	await _moment()
	await _press(KEY_F)
	_expect(main.dialogue._message.text != healthy_line, "another line for a hurt party")
	await _press(KEY_F)
	_expect(not main.session.needs_care(), "the clinic heals the whole party")
	_expect(_satchel(main) == satchel_before, "no cost")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved != null and saved.party[1].current_hp == saved.party[1].max_hp(), "the clinic saves")
	await _press(KEY_F)

	# Whoever has no treat left gets one, so that nobody is out of reach for good.
	main.session.inventory.remove_item(&"moss_biscuit", 99)
	main.session.inventory.remove_item(&"honeyed_seed", 99)
	for visit in 2:
		main.session.party[1].receive_damage(1 - visit)
		await _moment()
		await _press(KEY_F)
		var lines: PackedStringArray = []
		while main.dialogue.visible:
			lines.append(main.dialogue._message.text)
			await _press(KEY_F)
		_expect(" ".join(lines).contains("honeyed seed") == (visit == 0), "said on visit %d: %s" % [visit, lines])
		_expect(main.inventory.item_quantity(&"honeyed_seed") == 1, "one treat, and only for an empty satchel")
	_expect(SaveStore.new(_path).load_save().inventory.any(func(entry: InventoryEntry) -> bool: return entry.definition.id == &"honeyed_seed"), "and it is saved")

	# Out of reach the key does nothing.
	main.world.place_player(DOOR + Vector2(0, 80))
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "the clinic is out of reach")

	# A fainted creature is not sent out while another can battle.
	main.session.party[0].receive_damage(999)
	main.world.start_encounter(main.world.creature_named("Mossling"))
	_expect(main.battle.state.active(0) == main.session.party[1], "the healthy creature battles")
	await _choose(main, "Withdraw")
	await main.battle.hidden
	await _settle()
	main.free()

	# An older save can hold a party that has fainted: an encounter leads home.
	main = await _start()
	for creature: CreatureInstance in main.session.party:
		creature.receive_damage(999)
	main.session.save()
	main.free()
	main = await _start()
	_expect(main.session.next_fighter() == null, "everyone has fainted in the save")
	main.world.start_encounter(main.world.creature_named("Gloamoth"))
	await _settle()
	_expect(not main.battle.visible and main.world.player.position == ClinicInside.at(ClinicInside.BEDSIDE), "no battle, but the clinic")
	_expect(not main.session.needs_care(), "and healed")
	await _press(KEY_F)
	await _press(KEY_F)

	# TAB opens and closes the satchel, as the prompt says. So does Backspace.
	_expect(main.prompt.text.contains("TAB"), "the prompt names TAB")
	for key: Key in [KEY_TAB, KEY_BACKSPACE]:
		await _press(key)
		_expect(main.inventory.visible, "%s opens the satchel" % OS.get_keycode_string(key))
		await _press(key)
		_expect(not main.inventory.visible, "%s closes the satchel" % OS.get_keycode_string(key))
	main.free()

	_folder = null
	print("clinic: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	return main


## Press a command of the battle as soon as it is there.
func _choose(main: Main, command: String) -> void:
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node(command) as Button).pressed.emit()


func _satchel(main: Main) -> Dictionary:
	var quantities := {}
	for entry in main.session.inventory.entries():
		quantities[entry.definition.id] = entry.quantity
	return quantities


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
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


## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
