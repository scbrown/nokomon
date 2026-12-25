extends SceneTree
## On a phone the words that are read while playing are large enough: the goal at the top,
## a talk with the name of who speaks, a choice, the question for a name, and what a battle
## says. Their letters are at least LEAST screen pixels high, whole pixels of the font, and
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
const OPTIONS: Array[PackedStringArray] = [
	["Not yet", "Yes, back to the pool"],
	["Town", "Pool", "Farms", "Not now"],
]

var failures := 0
var main: Main
var finger: Finger
var _where := ""
## The layouts of a battle that were seen, see _test_tags().
var _layouts: Array[BattleLayout] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window in WINDOWS:
		for by_touch: bool in [false, true]:
			root.size = window
			_where = "%d x %d%s" % [window.x, window.y, ", by touch" if by_touch else ""]
			await _start()
			Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
			await _frames(5)
			await _test_goal()
			await _test_talk()
			await _test_choices()
			await _test_name()
			if by_touch:
				await _test_buttons()
			await _test_battle()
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
	main.dialogue.say("Corin Vale", [LONG_TALK])
	await _frames(6)
	for label: Label in [main.dialogue._speaker, main.dialogue._message, main.dialogue._hint]:
		_expect_readable(label, "the talk: '%s'" % label.text.left(20))
	_expect_inside(main.dialogue._panel, "the talk")
	main.dialogue._answered.emit(-1)
	await _frames(3)


func _test_choices() -> void:
	for options in OPTIONS:
		main.dialogue.choose("Send the water back to the pool? The mill will stand still for good.", options)
		await _frames(6)
		_expect_readable(main.dialogue._message, "the question")
		for button: Button in main.dialogue._options.get_children():
			_expect_readable(button, "the choice '%s'" % button.text)
			_expect_inside(button, "the choice '%s'" % button.text)
		_expect_inside(main.dialogue._panel, "%d choices" % options.size())
		main.dialogue._answered.emit(0)
		await _frames(3)


## The letters for a name are many and must be large enough for a finger: they are drawn as
## large as the rest of the interface where they would not fit larger. Nothing is cut off.
func _test_name() -> void:
	main.dialogue.ask("Mossling is your friend now. What will you call it?", "Mossling")
	await _frames(12)
	_expect_inside(main.dialogue._panel, "the name")
	for key: Button in main.dialogue._board.find_children("*", "Button", true, false):
		var font := key.get_theme_font("font")
		var needed := font.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size("font_size")).x
		var room := key.size.x
		_expect(needed <= room + 1.0, "%s: the key '%s' shows its letters: %d of %d" % [_where, key.text, needed, room])
	if main.dialogue.scale.y > 1.0:
		_expect_readable(main.dialogue._message, "the question for a name")
	main.dialogue._answered.emit(-1)
	await _frames(3)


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
		_expect_apart(battle, "the commands")
		battle._open_techniques()
		await _frames(2)
		_expect_apart(battle, "the techniques")
		battle._open_replacements()
		await _frames(2)
		_expect_apart(battle, "who comes in")
		battle._open_commands()
		await _frames(2)
	for card in battle.cards:
		card.set_left(0, 0)


## The marks of how many are left stand on the card itself, all of them, and lie on nothing
## of it: not on the name, the level, the HP, the bar, the medallions or the leaf.
func _expect_marks_free(card: BattleCard, still: int) -> void:
	var what := "%s: the %s marks" % [_where, "player's" if card._is_player else "opponent's"]
	var marks: Array[Rect2] = []
	var bright := 0
	for mark: Control in card._marks.get_children():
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
	var scale := place.size.x / card.size.x
	parts["the leaf"] = Rect2(place.end.x - BattleCard.LEAF * scale, place.position.y, BattleCard.LEAF * scale, place.size.y)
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
