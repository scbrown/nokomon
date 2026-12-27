extends SceneTree
## Plays whole battles through the real buttons of the running game, by keyboard,
## gamepad, mouse and touch, and checks that the screen shows what the engine decided.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const TREATS := [&"moss_biscuit", &"honeyed_seed"]
const OPPONENT_SIDE := BattleState.OPPONENT

var failures := 0
var _main: Main
var _screen: BattleScreen
## Every line the screen has shown in the present battle.
var _lines: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	Engine.time_scale = 30.0
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	process_frame.connect(_listen)
	await process_frame
	_test_words_fit()
	await _test_wild_battle()
	await _test_withdrawing()
	await _test_losing()
	await _test_six_against([_creature(&"gloamoth", 7), _creature(&"mossbarrow", 8), _creature(&"ampust", 7)])
	await _test_six_against([
		_creature(&"galewit", 7), _creature(&"gloamoth", 7), _creature(&"srmimilghel", 7),
		_creature(&"mirewarden", 7), _creature(&"lambcap", 7), _creature(&"kilnvole", 7),
	])
	await _test_hurry()
	Engine.time_scale = 1.0
	root.min_size = Vector2i.ZERO
	for size in [Vector2i(844, 390), Vector2i(390, 844)]:
		root.size = size
		await process_frame
		await _test_settling()
	_main.free()
	print("battle screen: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Words are cut off or wrapped too far when they are wider than their place.
func _test_words_fit() -> void:
	for move in ContentCatalog.moves():
		if move.is_instinct:
			_expect(BattleArt.text_width(move.display_name) <= 80, "%s fits on the Instinct button" % move.id)
			_expect(BattleArt.text_width(move.display_name + ": " + move.description) <= 700, "%s fits into two lines" % move.id)
		else:
			_expect(BattleArt.text_width(move.description) <= 340, "%s fits on its button" % move.id)


## Refused food, a technique, a faint with a replacement, a healing move, a
## switch, and food that is taken.
func _test_wild_battle() -> void:
	var pip := _creature(&"ampust", 5, "Pip", 12)
	var button := _creature(&"mossling", 5, "Button")
	button.wear(&"copper_goggles")
	var puddle := _creature(&"brackenewt", 6, "Puddle")
	_main.session.party.assign([pip, button, puddle])
	var results: Array[StringName] = []
	_start(func() -> void: results.append(await _main.world.start_encounter(_main.world.creature_named("Cindervole"))))
	await _until_menu()
	var vole := _screen.state.active(1)
	_expect(_screen.state._parties[1].size() == 1, "a wild creature is alone")
	_expect(_main.session.in_battle and not _main.world.player.input_enabled, "the world waits")
	_expect(_ids() == ["Techniques", "Instinct", "Switch", "Offer Food", "Withdraw"], "the commands: %s" % [_ids()])
	_expect(_focused() == "Techniques", "the first command has the focus")
	for command in _ids():
		var place := _button(command).get_global_rect().size
		_expect(place.x >= 96 and place.y >= 48, "%s is large enough for a thumb: %s" % [command, place])
	_expect(_screen._bubble.visible and _hint().contains("about to guard"), "the intent is shown: %s" % _hint())
	_expect(_screen.cards[0]._affinities.get_child_count() == 4, "both affinities of Ampust")
	_expect(_lines.has("Pip comes in.") and _lines.has("The wild Cindervole comes in."), "both come in: %s" % _lines)

	# By letter keys: to the food, which is refused and gone.
	for step in 3:
		await _key(KEY_D)
	_expect(_focused() == "Offer Food", "D moves the focus: %s" % _focused())
	var treats := _treats()
	await _key(KEY_F)
	# A refusal stays until a key is pressed.
	while not _screen._sign.text.contains("GO ON"):
		await process_frame
	await _key(KEY_F)
	await _until_menu()
	_expect(_treats() == treats - 1, "the food is taken out of the satchel")
	_expect(_lines.has(vole.definition.recruitment.hint), "a refusal explains itself: %s" % _lines)
	_expect(_screen.cards[1].stages.get("attack") == 1 and _screen.cards[1].stages.get("speed") == 1, "stages: %s" % _screen.cards[1].stages)

	# By arrows and Enter: a technique. Escape leads back to the commands.
	await _key(KEY_ENTER)
	_expect(_ids().slice(0, 3) == ["Wraith Pounce", "Locust Rasp", "Tomb Dust"], "three techniques: %s" % [_ids()])
	await _key(KEY_ESCAPE)
	_expect(_focused() == "Techniques", "Escape goes back")
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	_expect(_focused() == "Locust Rasp", "the arrows move the focus: %s" % _focused())
	await _key(KEY_UP)
	# So that the vole's answer is enough, whatever it deals.
	pip.current_hp = 1
	await _key(KEY_ENTER)
	await _until_menu()
	_expect(vole.current_hp < vole.max_hp() and _shown_hp(1) == vole.current_hp, "the technique hurt it")
	var effect: AtlasTexture = _screen.actors[1]._effect.texture
	_expect(effect.atlas.resource_path.ends_with("affinity_ghost.png"), "with the effect of its affinity")
	_expect(not _screen.actors[1]._effect.visible, "which is over")

	# Pip has fainted and somebody has to come in.
	_expect(pip.is_fainted() and _screen.state.needs_replacement(), "Pip has fainted")
	_expect(_lines.has("Pip faints.") and not _screen.actors[0].visible, "and is gone")
	_expect(_ids() == ["Party0", "Party1", "Party2"], "nothing else to choose: %s" % [_ids()])
	_expect(_button("Party0").disabled and _focused() == "Party1", "not Pip")
	await _key(KEY_ESCAPE)
	_expect(_ids().size() == 3, "and no way back")
	await _pad(JOY_BUTTON_A)
	await _until_menu()
	_expect(_screen.state.active(0) == button and _screen.cards[0]._name.text == "Button", "Button comes in")
	_expect(_screen.actors[0].portrait.cosmetic_layer.cosmetics == button.cosmetics, "wearing the goggles")

	# By gamepad: the Instinct heals.
	_lines.clear()
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(_focused() == "Instinct" and _hint().contains("Dew Rest"), "the pad moves the focus: %s" % _hint())
	await _pad(JOY_BUTTON_A)
	await _until_menu()
	_expect("\n".join(_lines).contains("Button recovers"), "Button heals: %s" % _lines)
	_expect(_shown_hp(0) == button.current_hp, "the card shows the new HP")

	# By mouse: a switch.
	await _click("Switch")
	_expect(_ids() == ["Party0", "Party1", "Party2", "Back"], "the party: %s" % [_ids()])
	_expect(_button("Party0").disabled and _button("Party1").disabled, "the fainted and the active one stay")
	await _click("Back")
	_expect(_focused() == "Switch", "Back goes back")
	await _tap("Switch")
	await _tap("Party2")
	await _until_menu()
	_expect(_lines.has("Button goes back.") and _screen.state.active(0) == puddle, "Puddle is in")

	# Tired out, it now takes the food.
	_expect(vole.current_hp <= vole.max_hp() * 0.7, "the vole is tired")
	treats = _treats()
	await _click("Offer Food")
	await _until_over()
	_expect(_main.progress.visible and vole.experience == 0 and puddle.experience > 0, "then those who fought get EXP")
	while _main.progress.visible:
		await _key(KEY_F)
	await process_frame
	_expect(_main.dialogue.visible and results.is_empty(), "then the friend gets a name")
	await _key(KEY_ENTER)
	await process_frame
	await process_frame
	_expect(results == ([&"befriended"] as Array[StringName]), "befriended: %s" % [results])
	_expect(_treats() == treats - 1, "one more treat is gone")
	_expect(_main.session.party.size() == 4 and _main.session.party[3] == vole, "the vole has joined")
	_expect(_screen.fought == ([pip, button, puddle] as Array[CreatureInstance]), "all three fought")
	_expect(_main.dialogue.visible, "the first friend: what to do with a party")
	await _key(KEY_F)
	await _key(KEY_F)
	await process_frame
	_expect(not _main.session.in_battle and _main.world.player.input_enabled, "the world goes on")


func _test_withdrawing() -> void:
	_main.session.heal_party()
	var results: Array[StringName] = []
	# Without food the command stays, but cannot be used.
	for id: StringName in TREATS:
		_main.session.inventory.remove_item(id, 99)
	_start(func() -> void: results.append(await _main.world.start_encounter(_main.world.creature_named("Mossling"))))
	await _until_menu()
	_expect(_button("Offer Food").disabled, "no food to offer")
	await _click("Offer Food")
	_expect(_ids().size() == 5, "a click on it does nothing")
	for step in 3:
		await _stick(1.0)
	_expect(_focused() == "Withdraw", "the stick moves the focus past it: %s" % _focused())
	await _pad(JOY_BUTTON_A)
	await _until_over()
	_expect(results == ([&"withdrawn"] as Array[StringName]), "withdrawn: %s" % [results])


func _test_losing() -> void:
	var weak := _creature(&"cindervole", 1, "Spark")
	_main.session.party.assign([weak])
	var results: Array[StringName] = []
	var strong: Array[CreatureInstance] = [_creature(&"mirewarden", 14)]
	_start(func() -> void: results.append(await _main.world.battle(strong, BattleState.Kind.GUARDIAN)))
	await _until_menu()
	_expect(_ids() == ["Techniques", "Instinct", "Switch", "Withdraw"], "no food for a guardian: %s" % [_ids()])
	_expect(_button("Withdraw").disabled and _button("Switch").disabled, "nowhere to go")
	while _screen.visible:
		await _choose_technique()
		await _until_menu()
	await process_frame
	_expect(results == ([&"lost"] as Array[StringName]), "lost: %s" % [results])
	_expect(_main.world.player.position == ClinicInside.at(ClinicInside.BEDSIDE) and not weak.is_fainted(), "healed at the clinic")
	await _key(KEY_F)
	await _key(KEY_F)
	_expect(not _main.dialogue.visible, "the doctor is done")


## Whatever happens, the cards agree with the engine whenever the player chooses.
## A full party against a rival's three, and against a full party: every card says how many
## of its side are left.
func _test_six_against(rivals: Array[CreatureInstance]) -> void:
	var party: Array[CreatureInstance] = [
		_creature(&"brackenewt", 6), _creature(&"cindervole", 6), _creature(&"gloamoth", 6),
		_creature(&"srmimilghel", 6), _creature(&"ampust", 6), _creature(&"mossling", 6),
	]
	_main.session.party.assign(party)
	var results: Array[StringName] = []
	_start(func() -> void: results.append(await _main.world.battle(rivals, BattleState.Kind.RIVAL)))
	await _until_menu()
	var turns := 0
	var replacements := 0
	while _screen.visible and turns < 100:
		turns += 1
		if _screen.state.needs_replacement():
			replacements += 1
			_expect(_ids().size() == 6, "six to choose from")
			await _key(KEY_ENTER)
		else:
			_check_cards(turns)
			if turns == 2 and not _button("Switch").disabled:
				_button("Switch").grab_focus()
				await _key(KEY_ENTER)
				# It starts at the one that is in, so go on to the next one.
				await _key(KEY_RIGHT)
				await _key(KEY_ENTER)
			else:
				await _choose_technique()
		await _until_menu()
	await process_frame
	while _main.progress.visible or _main.dialogue.visible:
		await _key(KEY_F)
	await process_frame
	_expect(results.size() == 1 and results[0] in [&"won", &"lost"], "six against %d ends: %s in %d turns" % [rivals.size(), results, turns])
	_expect(replacements > 0, "with replacements")
	var came_in := rivals.filter(func(creature: CreatureInstance) -> bool:
		return ["The opponent's %s comes in.", "The opponent's %s comes in fresh."].any(func(line: String) -> bool:
			return _lines.has(line % creature.nickname)
		)
	)
	_expect(came_in.size() == rivals.size() or results[0] == &"lost", "every rival creature came in: %s" % _lines)
	while _main.dialogue.visible:
		await _key(KEY_F)


## Holding a confirm key plays the same events in less time.
func _test_hurry() -> void:
	# Slowly enough that the frames do not blur the difference.
	Engine.time_scale = 5.0
	var seconds: Array[float] = []
	for held: bool in [false, true]:
		_main.session.party.assign([_creature(&"mossling", 5)])
		_start(func() -> void: await _main.world.start_encounter(_main.world.creature_named("Srmimilghel")))
		await _until_menu()
		await _key(KEY_ENTER)
		var played := 0.0
		_send_key(KEY_F, true)
		await process_frame
		_send_key(KEY_F, held)
		while _screen.menu.get_child_count() == 0:
			played += root.get_process_delta_time()
			await process_frame
		seconds.append(played)
		_send_key(KEY_F, false)
		await process_frame
		_expect(_screen.menu.get_child_count() == 5, "a held key chooses nothing by itself")
		_button("Withdraw").pressed.emit()
		await _until_over()
	_expect(seconds[1] < seconds[0] * 0.6, "holding the key hurries: %s" % [seconds])


## A tap to hurry the last line must not choose the command that appears under it.
func _test_settling() -> void:
	var results: Array[StringName] = []
	_start(func() -> void: results.append(await _main.world.start_encounter(_main.world.creature_named("Mossling"))))
	while _screen.menu.get_child_count() == 0:
		if _screen._message.visible:
			_touch(Vector2(root.size) * 0.8, true)
			_touch(Vector2(root.size) * 0.8, false)
		for frame in 6:
			await process_frame
	await _tap("Withdraw")
	if not _ids().has("Withdraw"):
		_expect(false, "%s: rapid taps withdrew during settling" % root.size)
		await _until_over()
		return

	var at := _button_center("Withdraw")
	_expect(_screen._settling > 0.0, "press before the menu settles")
	_touch(at, true)
	await _until_menu()
	_touch(at, false)
	await process_frame
	if not _ids().has("Withdraw"):
		_expect(false, "%s: releasing after settling withdrew" % root.size)
		await _until_over()
		return

	await _tap("Techniques")
	_expect(_ids().has("Back"), "a fresh tap opens techniques")
	await _key(KEY_ESCAPE)
	await _click("Techniques")
	_expect(_ids().has("Back"), "a click opens techniques")
	await _pad(JOY_BUTTON_B)
	_expect(_focused() == "Techniques", "the pad returns to commands")
	await _tap("Withdraw")
	await _until_over()
	_expect(results == ([&"withdrawn"] as Array[StringName]), "a fresh tap withdraws once")


# --- What the screen shows ---


func _check_cards(turn: int) -> void:
	for side in 2:
		var creature := _screen.state.active(side)
		var card := _screen.cards[side]
		_expect(_shown_hp(side) == creature.current_hp, "turn %d: HP of side %d" % [turn, side])
		_expect(card.status == creature.status, "turn %d: status of side %d" % [turn, side])
		_expect(card._name.text == creature.nickname, "turn %d: name of side %d" % [turn, side])
		_expect(card._level.text == "Lv. %d" % creature.level, "turn %d: level of side %d: %s" % [turn, side, card._level.text])
		_expect(_screen.actors[side].visible, "turn %d: side %d is on the field" % [turn, side])
		_expect(not card.is_fresh or _screen.state._fighter(side).charge == BattleRules.FRESH_CHARGE, "turn %d: side %d is fresh" % [turn, side])
		for stat: String in ["attack", "defense", "speed"]:
			var stage := _screen.state._fighter(side).stage(stat)
			_expect(card.stages.get(stat, 0) == stage, "turn %d: %s of side %d" % [turn, stat, side])
		var party: Array = _screen.state._parties[side]
		var able := party.filter(func(fighter: BattleFighter) -> bool: return fighter.can_fight()).size()
		if _screen._parties[OPPONENT_SIDE].size() > 1:
			_expect(card.all == party.size() and card.left == able, "turn %d: side %d has %d of %d left, the card says %d of %d" % [turn, side, able, party.size(), card.left, card.all])
			var bright := card._marks.get_children().filter(func(mark: Control) -> bool: return mark.modulate.a > 0.9).size()
			_expect(card._marks.get_child_count() == party.size() and bright == able, "turn %d: side %d shows it on the card" % [turn, side])
		else:
			_expect(card._marks.get_child_count() == 0, "turn %d: against one alone nobody counts" % turn)


func _shown_hp(side: int) -> int:
	return roundi(_screen.cards[side].hp_bar.hp)


func _hint() -> String:
	return _screen._label_of(_screen._hint).text


func _ids() -> Array:
	return _screen.menu.get_children().filter(func(child: Node) -> bool: return child is BattleButton).map(
		func(button: BattleButton) -> String: return button.name
	)


func _button(id: String) -> BattleButton:
	return _screen.menu.get_node(id)


func _focused() -> String:
	var owner := root.gui_get_focus_owner()
	return String(owner.name) if owner != null else ""


func _treats() -> int:
	var count := 0
	for id: StringName in TREATS:
		count += _main.inventory.item_quantity(id)
	return count


func _listen() -> void:
	var line := _screen._label_of(_screen._message).text
	if _screen._message.visible and not line.is_empty() and (_lines.is_empty() or _lines[-1] != line):
		_lines.append(line)


# --- Playing ---


func _start(battle: Callable) -> void:
	_lines.clear()
	battle.call()


func _choose_technique() -> void:
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)


## Until a menu is open and takes the confirming key.
func _until_menu() -> void:
	while _screen.visible and (_screen.menu.get_child_count() == 0 or _screen._settling > 0.0):
		await process_frame


func _until_over() -> void:
	while _screen.visible:
		await process_frame
	await process_frame


func _creature(id: StringName, level: int, given_name := "", lost := 0) -> CreatureInstance:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), level, given_name)
	creature.receive_damage(lost)
	return creature


func _key(code: Key) -> void:
	for pressed in [true, false]:
		_send_key(code, pressed)
		await process_frame


func _send_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _pad(index: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(event)
		await process_frame


func _stick(value: float) -> void:
	for tilt: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = tilt
		Input.parse_input_event(event)
		await process_frame


func _click(id: String) -> void:
	var at := _button_center(id)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = event.position
		Input.parse_input_event(event)
		await process_frame


func _button_center(id: String) -> Vector2:
	var button := _button(id)
	return root.get_final_transform() * button.get_global_transform_with_canvas() * (button.size / 2)


func _tap(id: String) -> void:
	var at := _button_center(id)
	for pressed in [true, false]:
		_touch(at, pressed)
		await process_frame


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = pressed
	event.position = at
	Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
