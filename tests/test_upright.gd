extends SceneTree
## In a window that is higher than wide every screen of the game has another arrangement:
## nothing is cut off or covered, the letters are large enough, and the backdrop of a
## battle is there once. Turning the window in the middle of something loses nothing.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIZES: Array[Vector2i] = [Vector2i(390, 800), Vector2i(360, 640), Vector2i(1170, 2532), Vector2i(700, 1000)]
## A capital of the smallest letters, in screen pixels at 390 x 800. It was about five.
const LOWEST_CAPITAL := 6.0
const LONGEST_NAME := "Mothwickling"

var failures := 0
var _main: Main
var _size: Vector2i


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	_test_shapes()
	await _test_start_menu()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", LONGEST_NAME)
	root.add_child(_main)
	for index in GameSession.MAX_PARTY_SIZE - 1:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6, LONGEST_NAME))
	for size in SIZES:
		await _resize(size)
		_expect(root.get_visible_rect().size.x >= PixelView.UPRIGHT_LAYOUT.x and root.get_visible_rect().size.y >= PixelView.UPRIGHT_LAYOUT.y, "the interface has its room: %s" % root.get_visible_rect())
		await _test_world()
		await _test_words_in_the_world()
		await _test_talks()
		await _test_told_beside()
		await _test_screens()
	await _test_battle()
	await _test_turning()
	await _test_five_decisions()
	_main.free()
	print("upright: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_shapes() -> void:
	_expect(PixelView.layout_for(Vector2(390, 800)) == PixelView.UPRIGHT_LAYOUT, "upright")
	for wide: Vector2 in [Vector2(480, 270), Vector2(1000, 700), Vector2(700, 700)]:
		_expect(PixelView.layout_for(wide) == PixelView.LAYOUT, "wide: %s" % wide)
	# The smallest windows that are allowed still have whole letters.
	for window: Vector2i in [PixelView.SMALLEST_WINDOW, PixelView.SMALLEST_UPRIGHT, Vector2i(390, 800)]:
		_expect(PixelView.interface_scale(PixelView.fit(window, PixelView.layout_for(window))) == PixelView.HALF, "whole letters at %s" % window)
		_expect(PixelView.battle_pixel(window, BattleLayout.for_window(window).view) == 1.0, "and in a battle at %s" % window)


func _test_start_menu() -> void:
	var folder := DirAccess.create_temp("nokomon_test_upright")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	for size in SIZES:
		await _resize(size)
		_check(menu, "start menu")
	_expect(not menu._for_adults.visible, "without a sound pack nothing is said about it")
	menu.free()
	# With one, the line about it lies apart from the menu, and gives way to the volumes.
	Sound.use_pack(SoundPack.new(folder.get_current_dir()))
	menu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	for size in SIZES:
		await _resize(size)
		_check(menu, "start menu for adults")
		var line := menu._for_adults.get_global_rect()
		_expect(menu._for_adults.is_visible_in_tree() and root.get_visible_rect().encloses(line), "it says who it is for at %s: %s" % [size, line])
		_expect(not line.intersects(menu._list.get_global_rect()), "apart from the menu at %s" % size)
	menu._on_sound_shown(true)
	_expect(not menu._for_adults.visible, "the volumes need the room")
	menu._on_sound_shown(false)
	_expect(menu._for_adults.visible, "and then it is back")
	menu.free()
	Sound.use_pack(null)


func _test_world() -> void:
	for by_touch: bool in [false, true]:
		Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
		for hint: String in StoryGuide.LINES.values():
			_main.notice.text = hint.replace("{name}", LONGEST_NAME)
			await _settle()
			_check(_main.get_node("Interface/Hud"), "world")
			var places: Array[Rect2] = [_main.notice.get_global_rect(), _main.prompt.get_global_rect()]
			if by_touch:
				_expect(_main.touch_controls.visible, "the controls show")
				places.append(_main.touch_controls._ring.get_global_rect())
				for button: TextureRect in _main.touch_controls._buttons.values():
					places.append(button.get_global_rect())
			for index in places.size():
				_expect(root.get_visible_rect().encloses(places[index]), "%s is on the screen" % places[index])
				for other in index:
					_expect(not places[index].intersects(places[other]), "%d and %d are apart, by touch: %s" % [index, other, by_touch])
	Prompts.use_device(Prompts.Device.KEYS, self)


## Also at the edge of the world, where the player is not in the middle of the view.
func _test_words_in_the_world() -> void:
	var words := WorldWords.new()
	_main.world.add_child(words)
	for place: Vector2 in [Vector2(430, 500), Vector2(1250, 620), Vector2(2600, 520)]:
		_main.world.place_player(place)
		await _settle()
		for text: String in ["Keep still.", "%s has found something." % LONGEST_NAME, "It slips into the grass. Stand still and it will come back."]:
			words.keep(text, _main.world.player.global_position + Vector2(0, WorldWords.BELOW))
			await _settle()
			var shown := words.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, words.size)
			_expect(root.get_visible_rect().encloses(shown), "'%s' is on the screen: %s" % [text, shown])
			_expect(words.get_visible_line_count() == words.get_line_count(), "all lines of '%s'" % text)
	words.free()


## The longest of what the storyteller says beside the main story, each where it is shown.
func _test_told_beside() -> void:
	var notices: Array = Telling.PLACES.values() + ContentCatalog.creatures().map(func(species: CreatureDefinition) -> String: return species.first_sight)
	for after: Dictionary in Telling.AFTER.values():
		notices.append_array(after.values())
	for text: String in _longest(notices):
		_main.notice.text = text
		await _settle()
		_check(_main.get_node("Interface/Hud"), "told in the world")
		_expect(not _main.notice.get_global_rect().intersects(_main.prompt.get_global_rect()), "apart from the line of help: %s" % text)
	_main.notice.text = ""
	var talks := Narration.lines().keys().filter(Narration.is_beside).map(func(line: StringName) -> String: return Narration.lines()[line])
	for text: String in _longest(talks):
		_main.dialogue.say("The stone", [text])
		await _settle()
		_check(_main.dialogue, "told in the box")
		_main.dialogue._answered.emit(-1)


func _longest(texts: Array) -> Array:
	texts.sort_custom(func(one: String, other: String) -> bool: return one.length() > other.length())
	return texts.slice(0, 4)


func _test_talks() -> void:
	var box := _main.dialogue
	box.say("Corin Vale", [WaterDecision.rival_lines(WaterDecision.POOL)[1]])
	await _settle()
	_check(box, "talk")
	_expect(not _main.prompt.visible, "the line with the keys is not behind it")
	# Large letters on a phone need more room, and there is a third of it at least above them.
	var free := 0.5 if box.scale.y == 1.0 else 1.0 / 3.0
	_expect(box.get_child(0).get_global_rect().position.y > root.get_visible_rect().size.y * free, "the talk leaves the upper part free")
	box._answered.emit(-1)
	box.choose("Send the water back to the pool? The mill will stand still for good.", ["Not yet", "Yes, back to the pool"])
	await _settle()
	_check(box, "choice")
	box._answered.emit(0)
	box.ask("%s is your friend now. What will you call it?" % LONGEST_NAME, LONGEST_NAME)
	await _settle()
	_check(box, "name")
	box._answered.emit(-1)
	await _settle()
	var naming := NamingBox.new()
	box.get_parent().add_child(naming)
	naming.ask("What will you call it?", LONGEST_NAME, Familiar.portrait_of(""))
	await _settle()
	_check(naming, "naming the familiar")
	naming.free()
	var listening: ListeningBox = _main.world.get_node("Listening")._box
	listening.choose(Familiar.portrait_of(""), OldTalk.REPLIES, "After?")
	await _settle()
	_check(listening, "showing a picture")
	listening._answered.emit(0)
	await _settle()


func _test_screens() -> void:
	var party := _main.party_screen
	party.open_party()
	await _settle()
	_check(party, "party")
	for fact: StringName in Familiar.MARKS.values():
		_main.session.world_state.set_fact(fact, true)
	# One more than there are now, with the longest name so far.
	var catalog := ContentCatalog._folder("adaptations")
	var next: AdaptationDefinition = ContentCatalog.adaptation(&"glide").duplicate()
	next.display_name = "Hear Old Voices"
	catalog[&"next"] = next
	party.open_party()
	party._familiar_card.grab_focus()
	await _settle()
	_check(party, "familiar with everything learned")
	_expect(party._skills.get_child_count() >= 7, "a sign for each thing that it has learned")
	for skill: Button in party._skills.get_children():
		skill.pressed.emit()
		await _settle()
		_check(party, "familiar, %s" % skill.text)
	catalog.erase(&"next")
	party._cards[0].grab_focus()
	await _settle()
	await _test_likeness(party)
	for open: Callable in [party._open_moves, party._open_outfit]:
		party._show_actions()
		open.call()
		await _settle()
		_check(party, "moves and outfit")
	party.open_sanctuary()
	await _settle()
	_check(party, "sanctuary")
	_main._close_party()
	_main._open_inventory()
	for category in InventoryScreen.CATEGORIES:
		_main.inventory._on_category_pressed(category)
		await _settle()
		_check(_main.inventory, "satchel")
	for hint: String in StoryGuide.LINES.values():
		_main.inventory._status_label.text = hint.replace("{name}", LONGEST_NAME)
		await _settle()
		_check(_main.inventory, "satchel, hint")
	_main._close_inventory()
	_main.journal.open()
	for page in _main.journal.page_count():
		_main.journal.turn_to(page)
		await _settle()
		_check(_main.journal, "journal")
	_main.journal.hide()
	_main._update_player_input()
	_main.pause.open()
	await _settle()
	_check(_main.pause, "pause")
	_main.pause._resume()


## At the end, because whoever decides about the water sees the closing picture afterwards.
func _test_five_decisions() -> void:
	for made: Array in [
		[&"pool_snags_cleared", 3], [&"guardian_calmed", true], [&"nurse_log", "broken"],
		[WaterDecision.FACT, WaterDecision.TOWN], [PathDecision.FACT, PathDecision.THROUGH],
	]:
		_main.session.world_state.set_fact(made[0], made[1])
	_main.journal.open()
	_main.journal.turn_to(_main.journal._decisions_page())
	await _settle()
	_expect(_main.session.journal.decisions().size() == 5, "all five are made")
	for size in SIZES:
		# The page stays open while somebody turns the phone, or while the bar of the browser goes away.
		for before: Vector2i in [Vector2i(size.y, size.x), size - Vector2i(0, 40)]:
			await _resize(before)
			await _resize(size)
			_check(_main.journal, "journal, five decisions, after %s" % before)
	# The caps are still open with all five made, and what the groups proposed for them is heard.
	await _test_heard_of([Proposals.HOLLOW], "five decisions and the caps heard of")
	# Or the old path is open beside the caps, and both questions share the right page.
	_main.session.world_state.set_fact(PathDecision.FACT, PathDecision.UNDECIDED)
	await _test_heard_of([Proposals.PATH, Proposals.HOLLOW], "four decisions, the path and the caps heard of")
	# With the answers whose prices are the longest.
	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_main.session.world_state.set_fact(PathDecision.FACT, PathDecision.AROUND)
	await _test_heard_of([Proposals.HOLLOW], "five decisions with long prices and the caps heard of")
	# The caps decided before the old path, which is still open.
	_main.session.world_state.set_fact(PathDecision.FACT, PathDecision.UNDECIDED)
	_main.session.world_state.set_fact(HollowDecision.FACT, HollowDecision.LEFT)
	await _test_heard_of([Proposals.PATH], "five decisions with the caps and the path heard of")
	_main.session.world_state.set_fact(HollowDecision.FACT, HollowDecision.UNDECIDED)
	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	_main.session.world_state.set_fact(PathDecision.FACT, PathDecision.THROUGH)


## The page of decisions while all that the groups proposed for `open` is heard, also on a desktop.
func _test_heard_of(open: Array[StringName], what: String) -> void:
	var facts := _main.session.world_state
	for decision in open:
		for group: StringName in Proposals.ALL[decision]:
			facts.set_fact(Proposals._heard(decision, group), true)
	_expect(Proposals.open_questions(facts) == open, "%s: open and heard of" % what)
	# The same page again would not be written anew.
	_main.journal.turn_to(_main.journal._places_page())
	_main.journal.turn_to(_main.journal._decisions_page())
	await _settle()
	for size: Vector2i in SIZES + [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		for before: Vector2i in [Vector2i(size.y, size.x), size - Vector2i(0, 40)]:
			await _resize(before)
			await _resize(size)
			_check(_main.journal, "journal, %s, after %s" % [what, before])
			_expect_beside_arrows("journal, %s" % what)
			_expect(_decided_on_page() == _main.session.journal.decisions().size(), "%s: nothing decided is gone at %s" % [what, size])
	for decision in open:
		for group: StringName in Proposals.ALL[decision]:
			facts.set_fact(Proposals._heard(decision, group), false)


## The arrows to turn the page cover no words.
func _expect_beside_arrows(what: String) -> void:
	for arrow: TextureRect in _main.journal._arrows:
		if not arrow.is_visible_in_tree():
			continue
		for label: Label in _main.journal.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and not label.text.is_empty():
				_expect(not arrow.get_global_rect().intersects(label.get_global_rect()), "%s: an arrow covers '%s'" % [what, label.text])


## How many decisions are written on the open page, with their title and their price.
func _decided_on_page() -> int:
	var words := " ".join(_main.journal.find_children("*", "Label", true, false).filter(
		func(label: Label) -> bool: return label.is_visible_in_tree()
	).map(func(label: Label) -> String: return label.text))
	return _main.session.journal.decisions().filter(
		func(decision: DecisionDefinition) -> bool: return decision.title in words and decision.price in words
	).size()


## The paper shows who is chosen, large, above the words about them.
func _test_likeness(party: PartyScreen) -> void:
	var drawn := PixelView.drawn_scale(root).x
	for place: int in [PartyScreen.FAMILIAR, 0, 1]:
		party._select(place)
		await _settle()
		_check(party, "party, chosen %d" % place)
		var likeness := party._likeness
		var picture := likeness._portrait.get_global_rect()
		_expect(likeness.get_parent().get_parent_control().get_global_rect().encloses(picture), "%d: the picture %s is on the paper" % [place, picture])
		_expect(picture.end.y <= party._note.get_global_rect().position.y, "%d: and above the words" % place)
		if _size == SIZES[0]:
			_expect(picture.size.y > 1.5 * PartyCard.PORTRAIT_SIZE, "%d: larger than on a card: %s" % [place, picture.size])
			_expect(is_equal_approx(likeness.grain() * drawn, roundf(likeness.grain() * drawn)), "%d: in whole pixels" % place)
	var strap := party._title.get_parent_control().get_parent_control().get_global_rect()
	var back := _main.touch_controls._back.get_global_rect()
	_expect(is_equal_approx(strap.get_center().y, back.get_center().y), "BACK is in the middle of the strap: %s in %s" % [back, strap])
	# Whoever has the longest words about them fits, too.
	var friend := _main.session.party[1]
	for species: CreatureDefinition in ContentCatalog.creatures():
		_main.session.party[1] = CreatureInstance.new(species, 12, LONGEST_NAME)
		_main.session.party[1].status = &"poisoned"
		party._show_mode(PartyScreen.Mode.DETAILS)
		await _settle()
		_check(party, "party, %s" % species.id)
	_main.session.party[1] = friend
	party._show_mode(PartyScreen.Mode.DETAILS)
	await _settle()
	var upright := _size
	var had_room := party._likeness.is_visible_in_tree()
	await _resize(Vector2i(1280, 720))
	_expect(not party._likeness.is_visible_in_tree(), "beside the party there is no room for it")
	await _resize(upright)
	_expect(party._likeness.is_visible_in_tree() == had_room, "upright it is as before")


func _test_battle() -> void:
	var battle := _main.battle
	Engine.time_scale = 10.0
	for kind: BattleState.Kind in [BattleState.Kind.WILD, BattleState.Kind.RIVAL]:
		await _resize(SIZES[0])
		_main.session.heal_party()
		_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)] as Array[CreatureInstance], kind)
		await _until_choice()
		for size in SIZES:
			await _resize(size)
			for open: Callable in [battle._open_party, battle._open_replacements, battle._open_techniques, battle._open_commands]:
				open.call()
				await _settle()
				_check(battle, "battle")
				_check_battle(battle)
		await _check_message(battle)
		battle._chosen.emit(battle.state.available_actions(0)[0])
		while battle.visible:
			if battle.menu.get_child_count() > 0:
				battle._chosen.emit(battle.state.available_actions(0)[0])
			await process_frame
		while not _main.world.player.input_enabled:
			await _settle()
			_check(_main.progress, "after the battle")
			_main.progress._advance()
			_main.dialogue._answered.emit(0)
	Engine.time_scale = 1.0


## A long line has room beside the key that goes on, and the words about that key too.
func _check_message(battle: BattleScreen) -> void:
	battle._close_menu()
	battle._message.show()
	battle._lesson.show()
	var line := battle._label_of(battle._message)
	line.text = "The opponent's %s uses Whispering Spores. " % LONGEST_NAME + "The opponent's %s is no longer Drowsy, and that works very well." % LONGEST_NAME
	for size in SIZES:
		await _resize(size)
		_check(battle, "battle, played")
		_expect(not line.get_global_rect().intersects(battle._sign.get_global_rect()), "the sign is beside the line")
		_expect(not battle._message.get_global_rect().intersects(battle._lesson.get_global_rect()), "the lesson does not cover it")
	for text: String in Telling.BATTLES.values():
		line.text = text
		await _settle()
		_check(battle, "battle, told")
	battle._message.hide()
	battle._lesson.hide()
	battle._open_commands()
	await _settle()


## Buttons, cards and creatures lie apart, and the backdrop is no wider than its picture.
func _check_battle(battle: BattleScreen) -> void:
	var places: Array[Rect2] = [battle.cards[0].get_global_rect(), battle.cards[1].get_global_rect()]
	for button: Control in battle.menu.get_children():
		places.append(button.get_global_rect())
	for index in places.size():
		_expect(root.get_visible_rect().encloses(places[index]), "battle: %s is on the screen" % places[index])
		for other in index:
			_expect(not places[index].intersects(places[other]), "battle: %d and %d are apart" % [index, other])
	var pixel: float = battle._view.get_global_transform().get_scale().x
	var shown: Rect2 = battle._field.get_global_rect()
	_expect(shown.size.y <= BattleLayout.BACKDROP.y * pixel + 1, "the backdrop is not repeated")
	_expect(shown.size.x + 1 >= root.get_visible_rect().size.x or shown.size.x >= battle._layout.view.x * pixel, "and as wide as the view")
	for side in 2:
		var feet: Vector2 = battle.actors[side].global_position
		_expect(shown.has_point(feet), "creature %d stands in the picture" % side)
		_expect(not places.any(func(place: Rect2) -> bool: return place.has_point(feet)), "and not behind a button")


## The same choice stays open, with the focus where it was.
func _test_turning() -> void:
	var battle := _main.battle
	_main.session.heal_party()
	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _until_choice()
	(battle.menu.get_node("Switch") as Button).grab_focus()
	await _resize(Vector2i(1280, 720))
	_expect(battle._layout.view == BattleLayout.wide.view and root.gui_get_focus_owner().name == "Switch", "the commands, turned")
	battle._open_party()
	await _resize(Vector2i(390, 800))
	_expect(battle._layout.view == BattleLayout.upright.view and battle.menu.has_node("Party5"), "the list, turned back")
	battle._go_back.call()
	battle._chosen.emit(BattleAction.withdraw())
	while battle.visible:
		await process_frame
	await _settle()
	_main.party_screen.open_party()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(390, 800), Vector2i(640, 360)]:
		await _resize(size)
		_check(_main.party_screen, "party, turned")
	_main._close_party()


## Everything with words on this screen lies in the window, and none are cut.
func _check(screen: Node, what: String) -> void:
	var window := root.get_visible_rect().grow(0.5)
	for control: Control in screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button) or control.text.is_empty():
			continue
		var area := control.get_global_rect()
		if _in_list(control):
			_expect(area.position.x >= 0 and area.end.x <= window.end.x, "%s: '%s' at %s" % [what, control.text, area])
		else:
			_expect(window.encloses(area), "%s: '%s' at %s of %s" % [what, control.text, area, window.size])
		var font: FontFile = control.get_theme_font("font")
		var size: int = control.get_theme_font_size("font_size")
		var drawn := (root.get_final_transform() * control.get_global_transform_with_canvas()).get_scale().y
		var glyph := font.get_glyph_index(font.fixed_size, "H".unicode_at(0), 0)
		var capital: float = font.get_glyph_size(0, Vector2i(font.fixed_size, 0), glyph).y * size / font.fixed_size * drawn
		_expect(capital >= LOWEST_CAPITAL, "%s: '%s' has capitals of %.1f" % [what, control.text, capital])
		if control is Label:
			_expect(control.get_visible_line_count() == control.get_line_count(), "%s: all lines of '%s'" % [what, control.text])
			if control.autowrap_mode != TextServer.AUTOWRAP_OFF:
				continue
			var words := font.get_multiline_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			_expect(words <= control.size.x + 1, "%s: '%s' takes %d of %d" % [what, control.text, words, control.size.x])
		else:
			var style: StyleBox = control.get_theme_stylebox("normal")
			var room := control.size.x - style.content_margin_left - style.content_margin_right
			if (control as Button).autowrap_mode != TextServer.AUTOWRAP_OFF:
				# An answer in large letters may take two lines, if the button is high enough for them.
				var lines := font.get_multiline_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, room, size).y
				var height := control.size.y - style.content_margin_top - style.content_margin_bottom
				_expect(lines <= height + 1, "%s: button '%s' needs %d of %d high" % [what, control.text, lines, height])
				continue
			var words := font.get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			_expect(words <= room + 1, "%s: button '%s' takes %d of %d" % [what, control.text, words, control.size.x])
	for panel: PanelContainer in screen.find_children("*", "PanelContainer", true, false):
		if panel.is_visible_in_tree() and not _in_list(panel):
			_expect(window.encloses(panel.get_global_rect()), "%s: a frame at %s of %s" % [what, panel.get_global_rect(), window.size])


## A list can be scrolled.
func _in_list(control: Control) -> bool:
	var parent := control.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	return parent != null


func _until_choice() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame


func _resize(size: Vector2i) -> void:
	_size = size
	root.size = size
	await _settle()


func _settle() -> void:
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d: %s" % [_size.x, _size.y, label])
