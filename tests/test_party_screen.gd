extends SceneTree
## Plays the party screen, the sanctuary and the naming of a new friend in the
## running game with a temporary save: once with the keyboard only, once with a
## gamepad only, in the smallest window.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const KEYS: Dictionary[String, Key] = {
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "choose": KEY_F, "back": KEY_ESCAPE,
	"party": KEY_P, "satchel": KEY_TAB, "next pocket": KEY_E, "use": KEY_ENTER, "satchel right": KEY_RIGHT,
}
const BUTTONS: Dictionary[String, JoyButton] = {
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP,
	"down": JOY_BUTTON_DPAD_DOWN, "choose": JOY_BUTTON_A, "back": JOY_BUTTON_B, "party": JOY_BUTTON_X,
	"satchel": JOY_BUTTON_Y, "next pocket": JOY_BUTTON_RIGHT_SHOULDER, "use": JOY_BUTTON_A,
	"satchel right": JOY_BUTTON_DPAD_RIGHT,
}

var failures := 0
var _folder: DirAccess
var _path: String
var _gamepad := false
var _main: Main
var _screen: PartyScreen
var _session: GameSession


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(640, 360)
	for gamepad: bool in [false, true]:
		_gamepad = gamepad
		_folder = DirAccess.create_temp("nokomon_party_test")
		_path = _folder.get_current_dir().path_join("save.json")
		await _start()
		await _test_naming_a_new_friend()
		_add_friends()
		await _test_order()
		await _test_moves()
		await _test_tending()
		await _test_name()
		await _test_outfit()
		await _test_familiar()
		await _test_satchel()
		await _test_sanctuary()
		await _test_restart()
		_main.free()
	await _test_mouse()
	await _test_everything_fits()
	_main.free()
	_folder = null
	print("party screen: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	_screen = _main.party_screen
	_session = _main.session
	await _settle()


## A Mossling joins after a battle and is named at once.
func _test_naming_a_new_friend() -> void:
	_main.world.start_encounter(_main.world.creature_named("Mossling"))
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	var offers := _main.battle.menu.get_children().filter(func(button: Node) -> bool: return button.name == &"Offer Food")
	(offers[0] as Button).pressed.emit()
	while not _main.progress.visible:
		await process_frame
	await _settle()
	await _press("party")
	_expect(_main.progress.visible and not _screen.visible, "the party stays closed until the EXP is counted")
	await _press("choose")
	await _press("choose")
	_expect(not _main.progress.visible, "the EXP is counted")
	_expect(_main.dialogue.visible and not _main.world.player.input_enabled, "a new friend is named at once")
	await _write("Button")
	_expect(_session.party[1].nickname == "Button", "its name: %s" % _session.party[1].nickname)
	_expect(_saved().party[1].nickname == "Button", "the name is saved")
	for words: String in ["Press X to look" if _gamepad else "Press P to look", "OUTFIT"]:
		_expect(_main.dialogue.visible and _main.dialogue._message.text.contains(words), "the first friend: %s" % words)
		await _press("choose")
	_expect(_main.world.player.input_enabled, "then the player may walk")


func _add_friends() -> void:
	_session.party[1].level = 7
	_session.party[1].learn(&"ivy_snare")
	_session.party[1].learn(&"moss_poultice")
	for friend: Array in [[&"brackenewt", 5], [&"kilnvole", 10], [&"gloamoth", 6], [&"mossbarrow", 9], [&"cindervole", 3], [&"mirewarden", 9]]:
		_session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), friend[1]))
	_session.party[2].receive_damage(12)
	_session.party[2].status = &"poisoned"


func _test_order() -> void:
	var button := _session.party[1]
	await _press("party")
	_expect(_screen.visible and not _main.world.player.input_enabled, "the party opens and the player stands still")
	_expect(_focused() == _screen._cards[0], "the leader first")
	for card in _screen._cards:
		var creature := _session.party[card.place]
		_expect(card.creature == creature and card._name.text == creature.nickname, "place %d" % card.place)
		_expect(card._hp.value == creature.current_hp and card._hp.max_value == creature.max_hp(), "HP %d" % card.place)
		_expect(card._experience.max_value == creature.experience_to_next_level(), "EXP %d" % card.place)
		_expect(card._species.text == "%s  Lv %d" % [creature.definition.species_name, creature.level], "species and level %d" % card.place)
	_expect(_screen._cards[2]._icons.get_child_count() == 2, "affinity and status")
	await _press("right")
	var shown := _texts(_screen._side)
	for text: String in ["Button", button.definition.species_text, "Trait: Dew Drinker", "Stump Bump", "Plant 7"]:
		_expect(shown.has(text), "the details show '%s': %s" % [text, shown])

	# Changing their mind, then changing the order.
	await _press("choose")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.ORDER, "asked for the other place")
	await _press("left")
	await _press("back")
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _session.party[1] == button, "back changes nothing")
	await _press("choose")
	await _press("left")
	await _press("choose")
	_expect(_session.party[0] == button and _session.next_fighter() == button, "Button leads")
	_expect(_saved().party[0].nickname == "Button", "the order is saved")
	_expect(_focused() == _screen._cards[0], "the focus stays with the friend")


func _test_moves() -> void:
	var button := _session.party[0]
	_expect(button.equipped_moves == [&"leaf_flick", &"burr_toss", &"stump_bump", &"dew_rest"], "before: %s" % [button.equipped_moves])
	await _press("choose")
	await _press("right")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.MOVES and _screen._rows.size() == 4, "four moves")
	await _press("down")
	_expect(_screen._note.text == ContentCatalog.move(&"burr_toss").description, "what the move does")
	await _press("choose")
	_expect(_screen._rows.size() == 1, "one other technique, and no Instinct among them")
	await _press("choose")
	_expect(button.equipped_moves == [&"leaf_flick", &"ivy_snare", &"stump_bump", &"dew_rest"], "a technique changed: %s" % [button.equipped_moves])
	_expect(_focused() == _screen._rows[1], "the focus stays at the changed move")
	await _press("down")
	await _press("down")
	await _press("choose")
	await _press("choose")
	_expect(button.equipped_moves[-1] == &"moss_poultice" and button.equipped_moves.size() == 4, "the Instinct changed")
	_expect(_saved().party[0].equipped_moves == button.equipped_moves, "the moves are saved")

	# A free place takes one more, wherever the player asks for it.
	button.equip([&"stump_bump", &"dew_rest"] as Array[StringName])
	_screen._show_mode(PartyScreen.Mode.MOVES)
	_screen._rows[2].grab_focus()
	await _press("choose")
	await _press("choose")
	_expect(button.equipped_moves == [&"stump_bump", &"leaf_flick", &"dew_rest"], "a free place is filled: %s" % [button.equipped_moves])
	await _press("back")
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _focused() == _screen._rows[1], "back to MOVES")


## Button has Dew Rest or Moss Poultice equipped. Whatever is changed here is put back.
func _test_tending() -> void:
	var button := _session.party[0]
	var hurt := _session.party[2]
	var kept := [button.equipped_moves.duplicate(), hurt.current_hp, hurt.status, _session.party[3].current_hp]
	button.heal()
	button.equip([&"leaf_flick", &"burr_toss", &"stump_bump", &"moss_poultice"])
	hurt.current_hp = 5
	hurt.status = &"poisoned"
	_session.party[3].current_hp = 0
	await _press("back")
	await _press("back")
	await _press("party")
	_expect(_texts(_screen._cards[0]).has("Can tend"), "the card says who can tend: %s" % [_texts(_screen._cards[0])])
	_expect(not _texts(_screen._cards[1]).has("Can tend"), "and nobody else")
	_screen._cards[0].grab_focus()
	await _press("choose")
	_expect(_screen._rows.map(func(row: Button) -> String: return row.text) == ["ORDER", "MOVES", "NAME", "OUTFIT", "TEND"], "a fifth action")
	for step in 4:
		await _press("right")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.TEND and _screen._status.text.contains("Moss Poultice"), "asked for whom: %s" % _screen._status.text)
	await _press("back")
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _focused().text == "TEND", "back to TEND")
	_expect(not button.has_tended and hurt.current_hp == 5, "nothing has happened")

	# Refused: one who has fainted, and one who is well.
	await _press("choose")
	_screen._cards[3].grab_focus()
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.TEND and _screen._status.text.contains("fainted"), "not a fainted one: %s" % _screen._status.text)
	_screen._cards[0].grab_focus()
	await _press("choose")
	_expect(not button.has_tended and _screen._status.text.contains("needs no tending"), "nor a healthy one: %s" % _screen._status.text)

	_screen._cards[2].grab_focus()
	await _press("choose")
	var restored := roundi(hurt.max_hp() * 0.25)
	_expect(hurt.current_hp == 5 + restored and hurt.status.is_empty(), "a quarter of its HP, and no poison: %d" % hurt.current_hp)
	_expect(_screen._status.text.contains("%d HP" % restored), "the screen says how much: %s" % _screen._status.text)
	_expect(_texts(_screen._cards[0]).has("Has tended"), "and who has done so")
	_expect(_saved().party[0].has_tended and _saved().party[2].current_hp == hurt.current_hp, "it is saved")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _screen._status.text.contains("needs rest"), "once until it rests: %s" % _screen._status.text)

	button.heal()
	button.equip(kept[0])
	hurt.current_hp = kept[1]
	hurt.status = kept[2]
	_session.party[3].current_hp = kept[3]
	_session.save()
	_screen._show_mode(PartyScreen.Mode.DETAILS)
	_screen._rows[1].grab_focus()


func _test_name() -> void:
	var button := _session.party[0]
	await _press("right")
	await _press("choose")
	_expect(_main.dialogue.visible, "the box for the name opens")
	await _write("")
	_expect(button.nickname == "Button", "never empty: '%s'" % button.nickname)
	_expect(_focused() == _screen._rows[2] and not _main.world.player.input_enabled, "back to NAME, and nobody walks")
	await _press("choose")
	await _write("Pip")
	_expect(button.nickname == "Pip" and _screen._cards[0]._name.text == "Pip", "renamed: '%s'" % button.nickname)
	_expect(_saved().party[0].nickname == "Pip", "the new name is saved")


func _test_outfit() -> void:
	var pip := _session.party[0]
	var kilnvole := _session.party[3]
	_session.dress(kilnvole, &"copper_goggles")
	await _press("right")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.OUTFIT and _screen._rows.size() == 2, "head and neck")
	await _press("choose")
	_expect(_texts(_screen._rows[0]).has("On Kilnvole"), "the list says who wears it")
	await _press("choose")
	_expect(pip.cosmetics == {&"head": &"copper_goggles"} and kilnvole.cosmetics.is_empty(), "put on, and off the other")
	_expect(_screen._cards[0]._portrait.cosmetic_layer.cosmetics == pip.cosmetics, "seen on the card")
	_expect(_main.world.creature_named("Mossling").cosmetics.is_empty(), "the wild one of its species wears nothing")
	await _press("down")
	await _press("choose")
	await _press("choose")
	_expect(pip.cosmetics.size() == 2, "something for the neck")
	await _press("up")
	await _press("choose")
	_expect(_texts(_screen._rows[0]).has("Take off"), "it can be taken off")
	await _press("choose")
	_expect(pip.cosmetics == {&"neck": &"green_neckerchief"}, "taken off")
	_expect(_saved().party[0].cosmetics == pip.cosmetics, "the outfit is saved")
	await _press("back")
	# So can the first friend of every player.
	await _press("up")
	await _press("right")
	await _press("choose")
	for step in 3:
		await _press("right")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.OUTFIT and _screen._rows.size() == 2, "Ampust has a head and a neck, too")
	await _press("choose")
	await _press("choose")
	var ampust := _session.party[1]
	_expect(ampust.definition.id == &"ampust" and ampust.cosmetics == {&"head": &"copper_goggles"}, "and wears goggles: %s" % ampust.cosmetics)
	_expect(_screen._cards[1]._portrait.cosmetic_layer.cosmetics == ampust.cosmetics, "seen on the card")
	await _press("choose")
	await _press("choose")
	_expect(ampust.cosmetics.is_empty(), "and takes them off")
	await _press("back")
	await _press("back")
	_expect(_screen.visible and _focused() == _screen._cards[1], "back to the card")
	# With two pairs in the satchel, two wear them and nobody gives one up.
	var goggles := ContentCatalog.item(&"copper_goggles")
	var pairs := _session.inventory.find_entry(&"copper_goggles").quantity
	_session.inventory.add_item(goggles, 2 - pairs)
	_session.dress(kilnvole, &"copper_goggles")
	var message := _screen._change_accessory(pip, goggles)
	_expect(not message.contains("gave it up") and kilnvole.cosmetics.has(&"head") and pip.cosmetics.has(&"head"), "two pairs, two wearers: " + message)
	message = _screen._change_accessory(ampust, goggles)
	_expect(message.contains("gave it up") and _session.wearers_of(&"copper_goggles").size() == 2, "a third takes one from somebody: " + message)
	message = _screen._change_accessory(ampust, goggles)
	_expect(message.contains("takes off") and _session.wearers_of(&"copper_goggles").size() == 1, "and gives it back: " + message)
	_expect(_saved().party.filter(func(creature: CreatureInstance) -> bool: return creature.cosmetics.has(&"head")).size() == 1, "saved")
	_session.inventory.remove_item(&"copper_goggles", 1)
	for creature in _session.party:
		_session.undress(creature, &"head")
	await _press("back")
	_expect(not _screen.visible and _main.world.player.input_enabled, "and out")


## The familiar has its own card above the party's, with a name and an outfit.
func _test_familiar() -> void:
	var familiar := _session.familiar
	var pip := _session.party[0]
	var party := _names(_session.party)
	await _press("party")
	await _press("right")
	await _press("right")
	_expect(_focused() == _screen._rows[0] and _screen._selected == 1, "from the second friend to its actions")
	await _press("up")
	await _press("up")
	_expect(_focused() == _screen._familiar_card, "up to the familiar")
	_expect(_screen._familiar_card._name.text == "Wick", "its name on the card")
	var shown := _texts(_screen._side)
	_expect(shown.has("Wick") and shown.has(PartyScreen.ABOUT_FAMILIAR), "the details show it: %s" % [shown])
	_expect(_screen._rows.map(func(row: Button) -> String: return row.text) == ["NAME", "OUTFIT"], "no moves and no order")
	await _press("left")
	_expect(_focused() == _screen._cards[1] and _screen._rows.size() == 4, "back to the second friend")
	await _press("up")
	await _press("down")
	_expect(_focused() == _screen._rows[0], "down to what can be changed")
	await _press("choose")
	await _write("Fig")
	_expect(familiar.called() == "Fig" and _screen._familiar_card._name.text == "Fig", "renamed: '%s'" % familiar.called())
	_expect(_saved().world.get_fact(&"familiar_name") == "Fig", "the name is saved")
	await _press("right")
	await _press("choose")
	_expect(_screen._mode == PartyScreen.Mode.OUTFIT and _texts(_screen._side).has("Fig's outfit"), "its outfit")
	await _press("choose")
	await _press("choose")
	_expect(familiar.cosmetics == {&"head": &"copper_goggles"}, "goggles on its head")
	await _press("down")
	await _press("choose")
	_expect(_texts(_screen._rows[0]).has("On Pip"), "the neckerchief is on Pip")
	await _press("choose")
	_expect(familiar.cosmetics.size() == 2 and pip.cosmetics.is_empty(), "the familiar takes it")
	_expect(_screen._familiar_card._outfit.cosmetics == familiar.cosmetics, "seen on its card")
	_expect(Familiar.new(_saved().world).cosmetics == familiar.cosmetics, "the outfit is saved")
	_expect(_names(_session.party) == party, "it takes no place in the party")
	await _press("up")
	await _press("choose")
	await _press("choose")
	_expect(familiar.cosmetics.size() == 1, "taken off")
	await _press("back")
	_expect(_focused().text == "OUTFIT", "back to OUTFIT")
	await _press("back")
	_expect(_focused() == _screen._familiar_card, "then to its card")
	await _press("back")
	_expect(not _screen.visible, "and out")
	_session.dress(pip, &"green_neckerchief")


## USE in the satchel leads to the same screen and back.
func _test_satchel() -> void:
	await _press("satchel")
	_expect(_focused() == _main.inventory._item_buttons[0], "the satchel opens at its first item")
	for step in 3:
		await _press("next pocket")
	await _press("satchel right")
	await _press("use")
	_expect(_screen.visible and not _main.inventory.visible, "who wears it?")
	await _press("choose")
	_expect(_main.inventory.visible and _session.party[0].cosmetics.size() == 2, "Pip does, and the satchel is open again")
	_expect(_main.inventory._status_label.text == "Pip now wears the Copper Goggles.", "said there: %s" % _main.inventory._status_label.text)
	_expect(_focused() == _main.inventory._item_buttons[0], "where the player left it")
	await _press("party")
	_expect(_screen.visible and not _main.inventory.visible, "from the satchel straight to the party")
	await _press("satchel")
	_expect(not _screen.visible and _main.inventory.visible, "and back")
	await _press("satchel")
	_expect(not _main.inventory.visible and _main.world.player.input_enabled, "closed")


func _test_sanctuary() -> void:
	var clinic := _main.world.get_node("Clinic")
	_expect(clinic.inside.guests.size() == 2, "both friends can be seen there")
	for guest: ClinicGuest in clinic.inside.guests:
		guest.stand_at(ClinicInside.at(Vector2(340, 120)))
	clinic._put_player(ClinicInside.at(ClinicInside.SHELTER_REACH.get_center()), "up")
	await _press("choose")
	_expect(_screen.visible and _screen._mode == PartyScreen.Mode.SANCTUARY, "the sanctuary opens at its shelter")
	var brackenewt := _session.party[2]
	var cindervole := _session.sanctuary[0]
	_screen._cards[2].grab_focus()
	await _press("choose")
	_expect(_screen._picked == _screen._cards[2], "the first of two")
	await _press("back")
	_expect(_screen._picked == null and _screen.visible, "back drops the choice")
	await _press("choose")
	await _press("up")
	await _press("right")
	await _press("right")
	_expect((_focused() as PartyCard).in_sanctuary, "over to the others")
	while (_focused() as PartyCard).place > 0:
		await _press("up")
	await _press("choose")
	_expect(_session.party[2] == cindervole and _session.sanctuary[0] == brackenewt, "they change places")
	_expect(brackenewt.current_hp == brackenewt.max_hp() and brackenewt.status.is_empty(), "whoever stays rests")
	var seen: Array = clinic.inside.guests.map(func(guest: ClinicGuest) -> CreatureInstance: return guest.friend)
	_expect(seen.has(brackenewt) and not seen.has(cindervole), "seen in the sanctuary")
	_expect(_saved().sanctuary[0].definition == brackenewt.definition, "saved")

	# All but one may stay, and the last must be able to battle.
	while _session.party.size() > 2:
		_session.exchange(2, _session.sanctuary.size())
	_session.party[0].receive_damage(999)
	_screen.open_sanctuary()
	await _press("right")
	await _press("choose")
	_screen._rows[-1].grab_focus()
	await _press("choose")
	_expect(_session.party.size() == 2 and _screen._status.text == PartyScreen.CANNOT_LEAVE, "refused: %s" % _screen._status.text)
	_screen._cards[0].grab_focus()
	await _press("choose")
	_screen._rows[-1].grab_focus()
	await _press("choose")
	_expect(_session.party.size() == 1 and not _session.party[0].is_fainted(), "the fainted one may stay")
	# The free place first, then who takes it.
	_screen._cards[1].grab_focus()
	await _press("choose")
	_screen._rows[0].grab_focus()
	await _press("choose")
	_expect(_session.party.size() == 2 and _session.party[1] == brackenewt, "one comes along")
	await _press("back")
	_expect(not _screen.visible, "closed")


func _test_restart() -> void:
	var names := _names(_session.party + _session.sanctuary)
	_main.free()
	await _start()
	_expect(_names(_session.party + _session.sanctuary) == names, "everyone is where they were")
	_expect(_session.familiar.called() == "Fig", "the familiar kept its name")
	_expect(_main.world.get_node("Clinic").inside.guests.size() == _session.sanctuary.size(), "all of them can be seen")


## Every step works with the mouse too; touch is sent as a mouse click.
func _test_mouse() -> void:
	_gamepad = false
	_folder = DirAccess.create_temp("nokomon_party_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	_add_two()
	await _press("party")
	await _click(_screen._cards[1])
	await _click(_screen._rows[1])
	_expect(_screen._mode == PartyScreen.Mode.MOVES, "MOVES by mouse")
	await _click(_screen._cards[2])
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _screen._selected == 2, "a card leaves the list")
	await _click(_screen._rows[0])
	await _click(_screen._cards[1])
	_expect(_session.party[1].nickname == "Second", "the order by mouse")
	await _click(_screen._cards[1])
	await _click(_screen._rows[3])
	await _click(_screen._rows[0])
	await _click(_screen._rows[0])
	_expect(_session.party[1].cosmetics.size() == 1, "an outfit by mouse")
	await _click(_screen._familiar_card)
	_expect(_screen._mode == PartyScreen.Mode.DETAILS and _screen._selected == PartyScreen.FAMILIAR, "the familiar by mouse")
	await _click(_screen._rows[1])
	await _click(_screen._rows[1])
	await _click(_screen._rows[0])
	_expect(_session.familiar.cosmetics.size() == 1, "and its outfit")
	await _press("back")
	await _press("party")


func _add_two() -> void:
	for given_name: String in ["First", "Second"]:
		_session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 7, given_name))


## Nothing pushes the footer off the screen or runs out of its card, for any
## species in its worst state, and all text is large enough at half size.
func _test_everything_fits() -> void:
	for definition in ContentCatalog.creatures():
		for state in 2:
			var creature := CreatureInstance.new(definition, 100, "WWWWWWWWWWWW")
			creature.experience = creature.experience_to_next_level() - 1
			creature.status = &"scorched"
			if state == 1:
				creature.receive_damage(9999)
			_session.party[0] = creature
			_screen.open_party()
			await _settle()
			_check_frame("%s %d" % [definition.id, state])
			if state == 1:
				continue
			for mode: PartyScreen.Mode in [PartyScreen.Mode.MOVES, PartyScreen.Mode.OUTFIT]:
				_screen._show_mode(mode)
				for row in _screen._rows:
					row.grab_focus()
					await _settle()
					_check_frame("%s %s" % [definition.id, row.text])
	_session.familiar.rename("WWWWWWWWWWWW")
	_session.world_state.set_fact(&"adaptation_glow", true)
	_screen.open_party()
	_screen._familiar_card.grab_focus()
	await _settle()
	_check_frame("familiar")
	_expect(_texts(_screen._side).any(func(text: String) -> bool: return text.begins_with("Glow: ")), "what it has learned")
	for fact: StringName in Familiar.MARKS.values():
		_session.world_state.set_fact(fact, true)
	# The vision names these eight, and there is room for as many.
	_screen.open_party()
	_screen._familiar_card.grab_focus()
	await _settle()
	_check_frame("familiar with everything learned")
	var skills := _screen._skills.get_children()
	_expect(skills.size() == ContentCatalog.adaptations().size() and skills.size() == 8, "a sign for each thing: %d" % skills.size())
	var side := _screen._side.get_global_rect()
	for index in skills.size():
		var adaptation := ContentCatalog.adaptations()[index]
		var button := skills[index] as Button
		button.grab_focus()
		await _settle()
		_expect(button.text == adaptation.display_name and (button.get_child(0) as TextureRect).texture == adaptation.sign_picture(), "%s has a sign and a name" % adaptation.id)
		_expect(adaptation.sign_picture() != null, "%s has a picture for its sign" % adaptation.id)
		_expect(side.encloses(button.get_global_rect()), "%s is on the page" % adaptation.id)
		_expect(_screen._skill_words.text == "%s: %s" % [adaptation.display_name, adaptation.description], "and is explained: %s" % _screen._skill_words.text)
		_expect(_texts(_screen._side).filter(func(text: String) -> bool: return ": " in text).size() == 1, "but no other one")
		_check_frame("familiar, " + adaptation.display_name)
	_screen._familiar_card.grab_focus()
	await _press("down")
	_expect(root.gui_get_focus_owner() == skills[0], "down from the card is the first of them")
	await _press("left")
	_expect(root.gui_get_focus_owner() == _screen._familiar_card, "and no friend is beside it")
	(skills.back() as Button).grab_focus()
	await _press("down")
	_expect(root.gui_get_focus_owner() in _screen._rows, "below the last are the actions")
	_screen.open_sanctuary()
	await _settle()
	_check_frame("sanctuary")
	for label: Label in _screen.find_children("*", "Label", true, false):
		_expect(label.get_theme_font_size("font_size") >= 16, "text is large enough: %s" % label.text)

	# The satchel's footer, with the longest things it says.
	_screen.hide()
	_main._open_inventory()
	for item in ContentCatalog.items():
		_main.inventory.show_status("Wwwwwwwwwwww now wears the %s. Mmmmmmmmmmmm gave it up." % item.display_name)
		await _settle()
		var footer := _main.inventory._status_label.get_parent() as Control
		_expect(_window().encloses(footer.get_parent_control().get_global_rect()), "the satchel's footer is on the screen")
		for label: Control in footer.get_children():
			_expect(_window().encloses(label.get_global_rect()), "'%s' is on the screen" % label.text)
			_expect(label.get_theme_font_size("font_size") >= 20, "and can be read at 640 x 360")


func _check_frame(what: String) -> void:
	var footer := _screen._status.get_parent().get_parent() as Control
	_expect(footer.get_global_rect().end.y <= 720.0 - 18.0, "%s: the footer stays in place" % what)
	_expect(_screen._side.get_parent_control().get_global_rect().end.x <= 1280.0 - 28.0, "%s: the right side stays in place" % what)
	_expect(_window().encloses(_screen._familiar_card.get_global_rect()), "%s: the familiar's card is on the screen" % what)
	_expect(_screen._familiar_card._name.get_global_rect().end.x < _screen._familiar_card.get_global_rect().end.x, "%s: its name fits" % what)
	for card in _screen._cards:
		var needed := card._content.get_combined_minimum_size()
		_expect(needed.x <= card.size.x and needed.y <= card.size.y, "%s: card %d holds %s in %s" % [what, card.place, needed, card.size])


func _window() -> Rect2:
	return root.get_visible_rect()


func _saved() -> SaveData:
	return SaveStore.new(_path).load_save()


func _names(creatures: Array[CreatureInstance]) -> Array:
	return creatures.map(func(creature: CreatureInstance) -> String: return creature.nickname)


func _texts(control: Control) -> Array[String]:
	var result: Array[String] = []
	for label: Label in control.find_children("*", "Label", true, false):
		result.append(label.text)
	return result


func _focused() -> Control:
	return root.gui_get_focus_owner()


## Clear the suggestion and write a name with the device in use.
func _write(text: String) -> void:
	# The box takes no confirming key at first, see tests/test_reader_pace.gd.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	if _gamepad:
		await _press("back")
		for letter in text:
			await _point_at(letter)
			await _press("choose")
		await _send_button(JOY_BUTTON_START)
		return
	await _send_key(KEY_BACKSPACE)
	for letter in text:
		await _send_key(OS.find_keycode_from_string(letter.to_upper()), letter)
	await _send_key(KEY_ENTER)


## Move the board's cursor to a letter, with the cross only.
func _point_at(letter: String) -> void:
	var board := _main.dialogue._board
	for step in 40:
		var place := Vector2i.ZERO
		for y in board._rows.size():
			for x in board._rows[y].size():
				if board._rows[y][x].text.to_upper() == letter.to_upper():
					place = Vector2i(x, y)
		if board._cursor == place:
			break
		if board._cursor.y != place.y:
			await _press("up")
		else:
			await _press("right")
	if board._rows[board._cursor.y][board._cursor.x].text != letter:
		await _send_button(JOY_BUTTON_X)


func _press(what: String) -> void:
	if _gamepad:
		await _send_button(BUTTONS[what])
	else:
		await _send_key(KEYS[what])


func _send_key(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _send_button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL (%s): %s" % ["gamepad" if _gamepad else "keyboard", label])
