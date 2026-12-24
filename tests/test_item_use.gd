extends SceneTree
## What USE in the satchel does: every item that has the button gives a sensible
## answer, and an item without a use has no button.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const LONGEST := 62
const COSMETICS := InventoryItemDefinition.Category.COSMETICS
const TREATS := InventoryItemDefinition.Category.TREATS

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_answers()
	_test_treats()
	_test_compass()
	await _test_satchel()
	print("item use: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_answers() -> void:
	var world := WorldState.new()
	world.set_fact(&"familiar_name", "Wwwwwwwwwwww")
	for item in ContentCatalog.items():
		if item.id == FieldJournal.ITEM:
			_expect(item.can_use, "the journal can be opened")
			continue
		if item.id == ItemUse.LETTER:
			_expect(item.can_use, "the letter can be read")
			continue
		if item.category == COSMETICS:
			_expect(item.can_use, "%s can be put on" % item.id)
			continue
		for place: Vector2 in [Vector2(430, 500), ExplorationWorld.CLINIC_DOOR, Vector2(2100, 900), ItemUse.SPRING]:
			var answer := ItemUse.answer(item, world, place)
			_expect(answer.is_empty() != item.can_use, "%s has an answer or no use: '%s'" % [item.id, answer])
			_expect(answer.length() <= LONGEST, "%s fits in one row: '%s'" % [item.id, answer])
	_expect(ItemUse.answer(ContentCatalog.item(&"signal_whistle"), world, Vector2.ZERO).contains("Wwwwwwwwwwww"), "the familiar hears the whistle")


## A treat names somebody who takes food and is there.
func _test_treats() -> void:
	var world := WorldState.new()
	var treat := ContentCatalog.item(&"moss_biscuit")
	_expect(treat.can_use and ContentCatalog.item(&"honeyed_seed").can_use, "treats can be used")
	var answers: Array[String] = []
	for friend: StringName in [&"", &"mossling", &"cindervole", &"srmimilghel", &"gloamoth", &"lambcap", &"sparchin", &"mossling_late", &"cindervole_late", &"gloamoth_late"]:
		if not friend.is_empty():
			world.set_fact(ContentCatalog.spawn(friend).fact(), true)
		answers.append(ItemUse.answer(treat, world, Vector2.ZERO))
		_expect(answers[-1].length() <= LONGEST, "one row: '%s'" % answers[-1])
	_expect(answers.slice(0, 7) == [
		"Hold it out to the Mossling just east of town.",
		"Tire the Cindervole in south Fernwood first, then offer it.",
		"Tire the Srmimilghel in mid Fernwood first, then offer it.",
		"Tire the Gloamoth north of the pool first, then offer it.",
		"Hold it out to the Lambcap on the farm pasture.",
		"Tire the Sparchin at the farm hedge first, then offer it.",
		"Hold it out to the Mossling south-east of town.",
	], "whom and where: %s" % [answers])
	_expect(answers[-1] == answers[6], "whoever has befriended everybody still finds one")
	for spawn in ContentCatalog.spawns():
		var takes_food := ItemUse.takes_food(ContentCatalog.creature(spawn.creature))
		_expect(not takes_food or not spawn.whereabouts.is_empty(), "%s: the place is known where food helps" % spawn.id)
		if not takes_food:
			_expect(not answers.any(func(line: String) -> bool: return line.contains(ContentCatalog.creature(spawn.creature).species_name)), "%s is never named for a treat" % spawn.id)


func _test_compass() -> void:
	var compass := ContentCatalog.item(&"wayfinder_compass")
	var world := WorldState.new()
	var spring := ItemUse.SPRING
	for case: Array in [
		[Vector2(430, 500), "points east"], [Vector2(1900, 1080), "points north-east"],
		[spring + Vector2(-500, 0), "to the east"], [spring + Vector2(0, 500), "to the north."],
		[spring + Vector2(-400, -400), "to the south-east"], [spring + Vector2(50, 0), "at the spring"],
		# The clinic's rooms lie far below the world.
		[ClinicInside.at(ClinicInside.BEDSIDE), "points east"],
	]:
		var answer := ItemUse.answer(compass, world, case[0])
		_expect(answer.contains(case[1]), "the needle at %s: '%s'" % [case[0], answer])


## The real button in the running game.
func _test_satchel() -> void:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	await process_frame
	main._open_inventory()
	var satchel := main.inventory
	var button := satchel._action_button
	var hurt := main.session.party[0]
	hurt.current_hp = 1
	for category in InventoryScreen.CATEGORIES:
		satchel._on_category_pressed(category)
		for index in satchel._visible_entries.size():
			satchel._select_entry(index)
			await process_frame
			var item := satchel._visible_entries[index].definition
			_expect(button.is_visible_in_tree() == item.can_use, "%s: a button only for a use" % item.id)
			if not item.can_use or category == COSMETICS or item.id == FieldJournal.ITEM:
				continue
			if item.id == ItemUse.LETTER:
				await _read_letter(main)
				continue
			var before := main.session.inventory.find_entry(item.id).quantity
			button.pressed.emit()
			var label := satchel._status_label
			_expect(label.text == ItemUse.answer(item, main.session.world_state, main.world.player.position), "%s answers: '%s'" % [item.id, label.text])
			_expect(main.notice.text == label.text, "%s: also on the HUD" % item.id)
			var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			_expect(width <= label.size.x, "%s: %d fits into %d" % [item.id, width, label.size.x])
			_expect(main.session.inventory.find_entry(item.id).quantity == before, "%s is not used up" % item.id)
			_expect(hurt.current_hp == 1, "%s heals nobody" % item.id)
	main.session.inventory.remove_item(&"moss_biscuit", 99)
	main.session.inventory.remove_item(&"honeyed_seed", 99)
	satchel._on_category_pressed(TREATS)
	_expect(satchel._visible_entries.is_empty() and not button.visible, "no button in an empty pocket")
	main.free()


## It opens over the world, and leads back to the letter in the satchel.
func _read_letter(main: Main) -> void:
	var letter: PackedStringArray = main.world.get_node("Clinic").LETTER
	main.inventory._action_button.pressed.emit()
	for line in letter:
		_expect(main.dialogue.visible and not main.inventory.visible, "the letter is open")
		_expect(main.dialogue._speaker.text == "Doctor's Letter" and main.dialogue._message.text == line, "it says: " + line)
		main.dialogue._answered.emit(-1)
		await process_frame
		await process_frame
	_expect(not main.dialogue.visible and main.inventory.visible, "then the satchel is back")
	_expect(not main.world.player.input_enabled, "and the player stands still")
	_expect(main.inventory._detail_name.text == "DOCTOR'S LETTER", "with the letter chosen: " + main.inventory._detail_name.text)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
