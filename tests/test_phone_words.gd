extends SceneTree
## On a phone the words that are read while playing are large enough: the goal at the top,
## a talk with the name of who speaks, a choice, the question for a name, what a battle
## says, and the name, the level and the HP on its cards. Their letters are at least
## LEAST screen pixels high, whole pixels of the font, and
## nothing of them is cut off or outside the window. The round buttons at the right let the
## world show through until a finger is on them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Finger := preload("res://tests/fixtures/finger.gd")
## Two phones held sideways, a wide window, a phone held upright and a high window.
const WINDOWS: Array[Vector2i] = [Vector2i(844, 390), Vector2i(667, 375), Vector2i(1280, 720), Vector2i(390, 844), Vector2i(720, 1280)]
## The size of the letters in screen pixels, at the least: about twice the height of a capital.
const LEAST := 14.0
## How high a capital is, of the size of the letters; a little more, to be safe.
const CAPITAL := 1.0
const LONG_TALK := "My mother carried water up from the river all summer, and the garden still went brown. Tonight she can stop."
## In the letters of the battle, a capital starts this many pixels below the top of its line
## and a g ends at the other.
const LETTER_TOP := 3
const LETTER_BOTTOM := 13
## Six friends for a battle; the first gets the widest name a player can give.
const FRIENDS: Array[StringName] = [&"ampust", &"drovewyrm", &"mirewarden", &"hodmadross", &"srmimilghel", &"levinback"]
## How many frames of a creature's stance are looked at, and how long each is.
const STANCE_STEPS := 40
const STANCE_STEP := 0.07
const OPTIONS: Array[PackedStringArray] = [
	["Not yet", "Yes, back to the pool"],
	["Town", "Pool", "Farms", "Not now"],
]

var failures := 0
var main: Main
var finger: Finger
var _where := ""
var _sideways := false
## The layouts of a battle that were seen, see _test_tags().
var _layouts: Array[BattleLayout] = []
## What is drawn in each picture of a creature, see _drawn_over_stance().
var _used: Dictionary[Texture2D, Rect2i] = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window in WINDOWS:
		for by_touch: bool in [false, true]:
			root.size = window
			_sideways = window.x > window.y and window.y <= 390
			_where = "%d x %d%s" % [window.x, window.y, ", by touch" if by_touch else ""]
			await _start()
			Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
			await _frames(5)
			await _test_goal()
			await _test_talk()
			await _test_choices()
			await _test_name()
			if _sideways:
				await _test_first_name()
			if by_touch:
				await _test_buttons()
			await _test_battle()
			await _test_cards(by_touch)
			main.free()
	Prompts.use_device(Prompts.Device.KEYS, self)
	for layout in [BattleLayout.wide, BattleLayout.upright, BattleLayout.wide_large, BattleLayout.upright_large]:
		_expect(layout in _layouts, "the tags were seen in a layout of %s" % layout.view)
	print("phone words: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_goal() -> void:
	main.notice.text = StoryGuide.LINES[StoryGuide.FIRST_FRIEND]
	await _frames(4)
	_expect_readable(main.notice, "the goal")
	# Shown in a large window first, as when a phone is turned or a window made smaller.
	var window := root.size
	root.size = Vector2i(1280, 720)
	main.notice.text = StoryGuide.LINES[StoryGuide.FIRST_FRIEND] + " "
	await _frames(4)
	root.size = window
	await _frames(4)
	_expect_readable(main.notice, "the goal, after the window changed")


func _test_talk() -> void:
	main.world.place_player(Vector2(1014, 570))
	if _sideways:
		main.dialogue.say("Corin Vale", ["Good morning."])
		await _frames(8)
		_expect(main.dialogue._panel.size.y + main.dialogue._from_edge() <= main.dialogue.size.y / 2, _where + " a short greeting leaves the middle clear")
		main.dialogue._answered.emit(-1)
		await _frames(3)
	main.dialogue.say("Corin Vale", [LONG_TALK])
	await _frames(6)
	for label: Label in [main.dialogue._speaker, main.dialogue._message, main.dialogue._hint]:
		_expect_readable(label, "the talk: '%s'" % label.text.left(20))
	_expect_inside(main.dialogue._panel, "the talk")
	main.dialogue._answered.emit(-1)
	await _frames(3)


func _test_choices() -> void:
	var cases := OPTIONS.duplicate()
	if _sideways:
		cases.append(PackedStringArray(["Send the water back to the pool", "Leave the water with the town", "Ask the keeper about the mill", "Leave it for now"]))
	for options in cases:
		main.dialogue.choose("Send the water back to the pool? The mill will stand still for good.", options)
		await _frames(6)
		_expect_readable(main.dialogue._message, "the question")
		for button: Button in main.dialogue._options.get_children():
			_expect_readable(button, "the choice '%s'" % button.text)
			_expect_inside(button, "the choice '%s'" % button.text)
		_expect_inside(main.dialogue._panel, "%d choices" % options.size())
		main.dialogue._answered.emit(0)
		await _frames(3)


## The longest question wraps on the smaller phone. Keep the name and DONE together.
func _test_name() -> void:
	main.dialogue.ask("Drovewyrm goes where you go, behind the last of you. What will you call it?", "Drovewyrm")
	await _frames(12)
	_expect_inside(main.dialogue._panel, "the name")
	if _sideways:
		main.dialogue._board._press(Vector2i(2, 0))
		await _frames(4)
		_expect_readable(main.dialogue._entry, "the name being written")
	for key: Button in main.dialogue._board.find_children("*", "Button", true, false):
		if _sideways:
			_expect_readable(key, "name key " + key.text)
		var font := key.get_theme_font("font")
		var needed := font.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size("font_size")).x
		var room := key.size.x
		_expect(needed <= room + 1.0, "%s: the key '%s' shows its letters: %d of %d" % [_where, key.text, needed, room])
	if main.dialogue.scale.y > 1.0:
		_expect_readable(main.dialogue._message, "the question for a name")
	main.dialogue._answered.emit(-1)
	await _frames(3)


func _test_first_name() -> void:
	var naming := NamingBox.new()
	main.dialogue.get_parent().add_child(naming)
	main.world.set_player_input_enabled(false)
	naming.ask("What will you call it?", "Wick", Familiar.portrait_of(""))
	await _frames(8)
	_expect_readable(naming._letters[0], "the first letter")
	_expect_readable(naming._done, "Done")
	naming._type("W")
	await _frames(4)
	_expect_readable(naming._field, "the familiar's new name")
	naming._answered.emit("W")
	naming.free()
	main.world.set_player_input_enabled(true)


func _test_buttons() -> void:
	var controls := main.touch_controls
	# Where the hand finds nobody.
	main.world.place_player(Vector2(1100, 900))
	main.world.player._facing = "down"
	await _frames(30)
	for action: StringName in [&"interact", &"open_inventory", &"open_party", &"pause"]:
		var button: Control = controls._buttons[action]
		_expect(button.visible and button.modulate.a <= 0.5, "%s: %s lets the world show through: %.2f" % [_where, action, button.modulate.a])
	_expect(controls._ring.modulate.a == 1.0, "%s: the ring at the left is whole" % _where)
	var hand: Control = controls._buttons[&"interact"]
	finger.main = main
	var at := Finger.place_of(hand).get_center()
	finger._touch(1, at, true)
	await _frames(2)
	_expect(hand.modulate.a == 1.0, "%s: and is whole under a finger: %.2f" % [_where, hand.modulate.a])
	finger._touch(1, at, false)
	await _frames(30)
	_expect(hand.modulate.a <= 0.5, "%s: and lets the world through again" % _where)
	await _end_talks()


func _test_battle() -> void:
	var foe := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)
	main.world.battle([foe] as Array[CreatureInstance], BattleState.Kind.WILD)
	var battle := main.battle
	for frame in 600:
		if battle.menu.get_child_count() > 0:
			break
		await process_frame
	await _frames(5)
	var hint := battle._label_of(battle._hint)
	_expect_readable(hint, "the battle's hint")
	_expect_inside(battle._hint, "the battle's hint")
	await _test_tags(battle)
	battle._chosen.emit(battle.state.available_actions(0)[0])
	await _frames(25)
	var message := battle._label_of(battle._message)
	_expect(battle._message.visible and not message.text.is_empty(), "%s: the battle says what happens" % _where)
	_expect_readable(message, "the battle's words")
	_expect_inside(battle._message, "the battle's words")
	battle._chosen.emit(BattleAction.withdraw())
	for frame in 1200:
		if not battle.visible:
			break
		if battle.menu.get_child_count() > 0:
			battle._chosen.emit(BattleAction.withdraw())
		battle._skips = true
		await process_frame
	await _end_talks()


## Both creatures carry every tag they can have at once: fresh, the status with the longest
## name and all three stages. Nothing of one side, card, tag or affinity, touches the other
## side, the hint, the events, the lesson, the rival's picture or an open list, and all of it
## stays in the view. With the commands open, the techniques and the choice of who comes in.
func _test_tags(battle: BattleScreen) -> void:
	if not battle._layout in _layouts:
		_layouts.append(battle._layout)
	if battle._layout.words == 1:
		_test_four_tags(battle)
	var longest: StatusDefinition
	for status in ContentCatalog.statuses():
		if longest == null or BattleArt.text_width(status.display_name.to_upper()) > BattleArt.text_width(longest.display_name.to_upper()):
			longest = status
	for card in battle.cards:
		card.set_fresh(true)
		card.set_status(longest.id)
		for stat in BattleCard.STAT_NAMES:
			card.set_stage(stat, -6)
	# And the marks of a full match, for six of whom three are left, then all six.
	for still: int in [3, 6]:
		for card in battle.cards:
			card.set_left(still, 6)
		await _frames(2)
		for card in battle.cards:
			_expect_marks_free(card, still)
			var tags := card._tags.get_children().filter(func(part: Node) -> bool: return part is NinePatchRect)
			_expect(tags.size() == 5, "%s: all five tags are drawn" % _where)
			var occupied: Array[Rect2] = [Finger.place_of(card)]
			for tag: Control in tags:
				var rect := Finger.place_of(tag)
				for other in occupied:
					_expect(not rect.intersects(other), "%s: tag %s overlaps %s" % [_where, rect, other])
				occupied.append(rect)
		_expect_apart(battle, "the commands")
		battle._open_techniques()
		await _frames(2)
		_expect_apart(battle, "the techniques")
		battle._open_replacements()
		await _frames(2)
		_expect_apart(battle, "who comes in")
		var question: Label = battle.menu.get_node("Question")
		if battle._layout.words > 1:
			_expect_readable(question, "who comes in next")
		if battle._layout == BattleLayout.wide_large:
			_expect(not Finger.place_of(question).intersects(_drawn_over_stance(battle.actors[1])), "%s: the question clears the opponent" % _where)
			_expect(question.has_theme_stylebox_override("normal"), "the question has its own ground")
		_expect_words_free(battle, question, "who comes in next")
		battle._open_commands()
		await _frames(2)


## The marks of how many are left stand on the card itself, all of them, and lie on nothing
## of it: not on the name, the level, the HP, the bar, the medallions or the leaf.
func _expect_marks_free(card: BattleCard, still: int) -> void:
	var what := "%s: the %s marks" % [_where, "player's" if card._is_player else "opponent's"]
	var marks: Array[Rect2] = []
	var bright := 0
	for mark: Control in card._marks.get_children():
		_expect(mark.get_rect().end.x <= card.size.x - BattleCard.LEAF, "%s: clear of the leaf" % what)
		marks.append(Finger.place_of(mark))
		bright += int(mark.modulate.a > 0.9 and mark.visible)
	_expect(marks.size() == 6, "%s: all six are there: %d" % [what, marks.size()])
	_expect(bright == still, "%s: %d of them bright: %d" % [what, still, bright])
	var parts: Dictionary[String, Rect2] = {
		"the name": _ink_of(card._name),
		"the level": _ink_of(card._level),
		"the bar": Finger.place_of(card.hp_bar),
	}
	if card._hp_text != null:
		parts["the HP"] = _ink_of(card._hp_text)
	for index in card._affinities.get_child_count():
		parts["medallion %d" % index] = Finger.place_of(card._affinities.get_child(index))
	var place := Finger.place_of(card)
	for mark in marks:
		_expect(place.grow(0.5).encloses(mark), "%s: %s is on the card %s" % [what, mark, place])
		for name: String in parts:
			_expect(not mark.intersects(parts[name]), "%s: %s lies on %s %s" % [what, mark, name, parts[name]])


## Where a label's letters are, in pixels of the window: as wide as its words, from the top
## of a capital to the foot of the line.
func _ink_of(label: Label) -> Rect2:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var line := font.get_height(size)
	var above := 0.0
	if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		above = maxf(0.0, (label.size.y - line) / 2.0)
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		above = maxf(0.0, label.size.y - line)
	var top := above + font.get_ascent(size) - CAPITAL * size
	var left := label.size.x - width if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	return label.get_global_transform_with_canvas() * Rect2(Vector2(left, top), Vector2(width, above + line - top))


## Side by side and upright, four tags: the status and three stages, or fresh, the status and
## two stages. Where they fit in one row of the room they stand where they stood before the
## layout said where they go: 20 above the player's card and 42 below the opponent's, from
## 18 right of its edge. Otherwise they go on in rows in their room.
func _test_four_tags(battle: BattleScreen) -> void:
	var status := ContentCatalog.statuses()[0]
	for status_of in ContentCatalog.statuses():
		if BattleArt.text_width(status_of.display_name.to_upper()) > BattleArt.text_width(status.display_name.to_upper()):
			status = status_of
	for fresh: bool in [false, true]:
		for card in battle.cards:
			card.set_left(6, 6)
			card.stages.clear()
			card.is_fresh = fresh
			card.set_status(status.id)
			for stat in BattleCard.STAT_NAMES.keys().slice(1 if fresh else 0):
				card.set_stage(stat, 2 if stat == "defense" else -1)
			var what := "%s, %s tags of the %s card" % [_where, "fresh and three" if fresh else "four", "player's" if card == battle.cards[0] else "opponent's"]
			_expect_marks_free(card, 6)
			var tags := card._tags_to_show(false)
			_expect(tags.size() == 4, "%s: four are shown" % what)
			var old := card.position + Vector2(18, -20 if card == battle.cards[0] else 42)
			var x := 0.0
			var expected: Array[Rect2] = []
			for tag in tags:
				expected.append(Rect2(old + Vector2(x, 0), Vector2(card._width_of(tag), BattleCard.TAG_HEIGHT)))
				x += card._width_of(tag) + BattleCard.TAG_GAP
			var drawn: Array[Rect2] = []
			for part: Control in card._tags.get_children():
				if part is NinePatchRect:
					drawn.append(Rect2(card.position + card._tags.position + part.position, part.size))
			_expect(drawn.size() == 4, "%s: four are drawn" % what)
			if x - BattleCard.TAG_GAP <= card.tag_room.size.x:
				_expect(drawn == expected, "%s: they stand where they stood, %s, not %s" % [what, expected, drawn])
			else:
				for rect in drawn:
					_expect(card.tag_room.grow(0.5).encloses(rect), "%s: %s goes on in the room %s" % [what, rect, card.tag_room])
	for card in battle.cards:
		card.stages.clear()
		card.set_fresh(false)


func _expect_apart(battle: BattleScreen, open: String) -> void:
	var view := Finger.place_of(battle._view)
	var sides: Array[Array] = []
	for card in battle.cards:
		var parts: Array[Rect2] = [Finger.place_of(card)]
		for layer: Control in [card._tags, card._affinities, card._marks]:
			for part: Control in layer.get_children():
				if part is NinePatchRect or layer != card._tags:
					parts.append(Finger.place_of(part))
		sides.append(parts)
	var others: Dictionary[String, Rect2] = {
		"the hint": Finger.place_of(battle._hint),
		"the events": Finger.place_of(battle._message),
		"the lesson": Finger.place_of(battle._lesson),
		"the rival": Finger.place_of(battle._rival),
	}
	for child: Control in battle.menu.get_children():
		others["the list '%s'" % child.name] = Finger.place_of(child)
	for side in sides.size():
		var what := "the player's" if side == BattleState.PLAYER else "the opponent's"
		for part: Rect2 in sides[side]:
			_expect(view.grow(0.5).encloses(part), "%s, %s: %s card %s is in the view %s" % [_where, open, what, part, view])
			for other: Rect2 in sides[1 - side]:
				_expect(not part.intersects(other), "%s, %s: %s card %s touches the other side's %s" % [_where, open, what, part, other])
			for name: String in others:
				_expect(not part.intersects(others[name]), "%s, %s: %s card %s touches %s %s" % [_where, open, what, part, name, others[name]])


## A battle with six friends, the first with the widest name a player can give at level 100,
## against the species with the longest name. Where the words are large, the name, the level
## and the HP on both cards are readable and fit their card, as do the names of every species
## and of everybody who waits in the world. With every tag on both sides nothing lies on the
## words or on a card. No card lies on a creature of any species on either ring, and in an
## upright window every species is whole in the picture.
func _test_cards(by_touch: bool) -> void:
	var party: Array[CreatureInstance] = []
	for index in FRIENDS.size():
		party.append(CreatureInstance.new(ContentCatalog.creature(FRIENDS[index]), 100, _widest_name() if index == 0 else ""))
	main.session.party = party
	var longest: CreatureDefinition
	for species in ContentCatalog.creatures():
		if longest == null or _width(species.species_name, 20) > _width(longest.species_name, 20):
			longest = species
	main.world.battle([CreatureInstance.new(longest, 100)] as Array[CreatureInstance], BattleState.Kind.WILD)
	var battle := main.battle
	for frame in 600:
		if battle.menu.get_child_count() > 0:
			break
		await process_frame
	await _frames(5)
	if battle._layout.words > 1:
		for card in battle.cards:
			_expect_card(card, "the %s card" % ("player's" if card == battle.cards[0] else "opponent's"))
		var names: Array[String] = []
		for species in ContentCatalog.creatures():
			names.append(species.species_name)
		for encounter in ContentCatalog.encounters():
			for creature in encounter.creatures + encounter.against_full_party:
				if not creature.given_name.is_empty():
					names.append(creature.given_name)
		var shown := battle.state.active(BattleState.OPPONENT)
		for name in names:
			var other := CreatureInstance.new(shown.definition, 100, name)
			battle.cards[1].show_creature(other, other.max_hp(), &"")
			_expect_fits(battle.cards[1], "the opponent's card with '%s'" % name)
		battle.cards[1].show_creature(shown, shown.max_hp(), &"")
	await _test_tags(battle)
	if not by_touch:
		await _test_creatures(battle)
	battle._chosen.emit(BattleAction.withdraw())
	for frame in 1200:
		if not battle.visible:
			break
		if battle.menu.get_child_count() > 0:
			battle._chosen.emit(BattleAction.withdraw())
		battle._skips = true
		await process_frame
	await _end_talks()
	main.session.party = [party[0]] as Array[CreatureInstance]


## The name, the level and the HP of a card are readable, and fit it.
func _expect_card(card: BattleCard, what: String) -> void:
	for label: Label in [card._name, card._level, card._hp_text]:
		if label != null:
			_expect_readable(label, "%s: '%s'" % [what, label.text])
	_expect_fits(card, what)


## Every word of the card lies in its frame, before the leaf of the player's, and no two
## of them lie on one another.
func _expect_fits(card: BattleCard, what: String) -> void:
	var words: Array[Rect2] = []
	for label: Label in [card._name, card._level, card._hp_text]:
		if label != null:
			words.append(_words_of(label))
	var room := Rect2(Vector2(8, 0), card.size - Vector2(16, 0))
	if card._hp_text != null:
		room.size.x = card.size.x - BattleCard.LEAF - room.position.x
	for index in words.size():
		_expect(room.grow(0.5).encloses(Rect2(words[index].position.x, 0, words[index].size.x, 1)), "%s: %s lies in the card %s" % [_where, what, words[index]])
		for other in index:
			_expect(not words[index].grow(1).intersects(words[other]), "%s: %s, words %s and %s lie apart" % [_where, what, words[index], words[other]])


## Where a label of a card draws its letters, in pixels of the card: as wide as they are,
## and from the top of a capital to the lowest pixel of a g.
func _words_of(label: Label) -> Rect2:
	var size := label.get_theme_font_size("font_size")
	var width := _width(label.text, size)
	var x := label.position.x
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x += label.size.x - width
	var pixel := size / float(BattleArt.TEXT_SIZE)
	return Rect2(x, label.position.y + LETTER_TOP * pixel, width, (LETTER_BOTTOM - LETTER_TOP) * pixel)


func _width(words: String, size: int) -> float:
	return BattleArt.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## The letters of the board for a name, the widest of them as often as a name may have.
func _widest_name() -> String:
	var widest := "A"
	for letters in NamingBoard.LETTER_ROWS:
		for letter in letters + letters.to_lower():
			if _width(letter, 20) > _width(widest, 20):
				widest = letter
	return widest.repeat(DialogueBox.NAME_LENGTH)


## Every species on both rings, over its stance: no part of a card lies on it where the words
## are large, and in an upright window it is whole in the picture, including Ampust.
func _test_creatures(battle: BattleScreen) -> void:
	var is_large := battle._layout.words > 1
	var is_upright := battle._layout.view.x < battle._layout.view.y
	if not is_large and not is_upright:
		return
	var window := root.get_visible_rect()
	var pixel := battle._view.get_global_transform_with_canvas().get_scale().x
	var parts: Array[Rect2] = []
	for card in battle.cards:
		parts.append(Finger.place_of(card))
		for layer: Control in [card._tags, card._affinities]:
			for part: Control in layer.get_children():
				if part is NinePatchRect or layer == card._affinities:
					parts.append(Finger.place_of(part))
	var shown: Array[CreatureInstance] = [battle.state.active(0), battle.state.active(1)]
	for species in ContentCatalog.creatures():
		for side in 2:
			var actor := battle.actors[side]
			actor.stand(CreatureInstance.new(species, 5))
			battle._fit_view()
			var drawn := _drawn_over_stance(actor)
			var what := "%s, %s on the %s ring" % [_where, species.id, "player's" if side == 0 else "opponent's"]
			if is_large:
				for part in parts:
					_expect(not part.intersects(drawn), "%s: a card %s lies on it %s" % [what, part, drawn])
			if is_upright:
				var cut := (maxf(window.position.x - drawn.position.x, 0.0) + maxf(drawn.end.x - window.end.x, 0.0)) / pixel
				_expect(cut <= 0.5, "%s: it is whole in the picture, but %.1f pixels of it are cut off" % [what, cut])
				if species.id == &"ampust":
					print("%s: %.1f pixels cut off" % [what, cut])
	for side in 2:
		battle.actors[side].stand(shown[side])
		battle._fit_view()


## What is drawn of a creature on the screen, in any frame of its stance.
func _drawn_over_stance(actor: BattleActor) -> Rect2:
	var result := Rect2()
	for step in STANCE_STEPS:
		var portrait := actor.portrait
		var picture := portrait.texture
		if not _used.has(picture):
			_used[picture] = picture.get_image().get_used_rect()
		var used: Rect2i = _used[picture]
		var zoom := portrait.size / picture.get_size()
		var part := portrait.get_global_transform_with_canvas() * Rect2(Vector2(used.position) * zoom, Vector2(used.size) * zoom)
		result = part if step == 0 else result.merge(part)
		portrait._process(STANCE_STEP)
	return result


## No list, no box and no card lies on these words.
func _expect_words_free(battle: BattleScreen, label: Label, what: String) -> void:
	var words := Finger.place_of(label)
	var others: Array[Rect2] = [Finger.place_of(battle._rival)]
	for card in battle.cards:
		others.append(Finger.place_of(card))
		for part: Control in card._tags.get_children():
			if part is NinePatchRect:
				others.append(Finger.place_of(part))
	for child: Control in battle.menu.get_children():
		if child != label:
			others.append(Finger.place_of(child))
	for other in others:
		_expect(not words.intersects(other), "%s: %s %s lies under %s" % [_where, what, words, other])


## Letters of LEAST screen pixels or more, whole pixels of the font, and every line shown.
func _expect_readable(control: Control, what: String) -> void:
	var size := control.get_theme_font_size("font_size")
	var scale := control.get_global_transform_with_canvas().get_scale().y * root.get_final_transform().get_scale().y
	if control is Label and (control as Label).label_settings != null:
		size = (control as Label).label_settings.font_size
	var pixels := size * scale
	_expect(control.is_visible_in_tree(), "%s: %s is shown" % [_where, what])
	_expect(pixels >= LEAST - 0.01, "%s: %s has letters of %.1f screen pixels" % [_where, what, pixels])
	# A pixel of the font is a whole number of screen pixels.
	var font := control.get_theme_font("font")
	if control is Label and (control as Label).label_settings != null:
		font = (control as Label).label_settings.font
	if font is FontFile and (font as FontFile).fixed_size > 0:
		var font_pixel := pixels / (font as FontFile).fixed_size
		_expect(absf(font_pixel - roundf(font_pixel)) < 0.01, "%s: %s has whole pixels: %.2f" % [_where, what, font_pixel])
	if control is Label:
		var label := control as Label
		_expect(label.get_visible_line_count() >= label.get_line_count(), "%s: %s shows %d of %d lines" % [
			_where, what, label.get_visible_line_count(), label.get_line_count()
		])
	_expect_inside(control, what)


func _expect_inside(control: Control, what: String) -> void:
	var place := Finger.place_of(control)
	_expect(root.get_visible_rect().grow(0.5).encloses(place), "%s: %s is in the window: %s" % [_where, what, place])


func _end_talks() -> void:
	for step in 40:
		if not main.dialogue.visible and not main.progress.visible and main.world.player.input_enabled:
			return
		if main.dialogue.visible:
			main.dialogue._answered.emit(0)
		elif main.progress.visible:
			main.progress._advance()
		await _frames(3)


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	root.add_child(main)
	finger = Finger.new(self)
	finger.main = main
	main.world._camera.position_smoothing_enabled = false
	await _frames(10)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
