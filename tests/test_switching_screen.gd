extends SceneTree
## What a player sees of a change of places, in a wide window and in one that is higher than
## wide: that the rival is about to call somebody back, the blow that punishes it, who comes
## in fresh, and before choosing what Switch does.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(360, 640)]

var failures := 0
var _main: Main
var _screen: BattleScreen
var _lines: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	Engine.time_scale = 10.0
	root.min_size = Vector2i.ZERO
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	process_frame.connect(_listen)
	for size in SIZES:
		root.size = size
		await process_frame
		await _test_battle(size)
	_main.free()
	print("switching on the screen: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_battle(size: Vector2i) -> void:
	_lines.clear()
	# Nobody suits Water worse than Fire, so Clinker is called back, and Undertow is for
	# whoever leaves.
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 8, "Puddle")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	var friends: Array[CreatureInstance] = [newt, CreatureInstance.new(ContentCatalog.creature(&"mossling"), 8, "Button")]
	var rivals: Array[CreatureInstance] = [
		CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 12, "Clinker"),
		CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 6, "Lantern"),
	]
	_screen.fight(friends, rivals, BattleState.Kind.RIVAL, _main.session.inventory)
	await _until_menu()
	var label := _screen._label_of(_screen._hint)
	_expect(_screen._bubble_icon.texture == BattleArt.texture("intent_switch"), "the picture over Clinker")
	_expect(_screen._bubble.is_visible_in_tree(), "is there")
	_expect(label.text.begins_with("The opponent's Clinker is about to be called back."), "and in words: %s" % label.text)
	_expect(not _screen.cards[0].is_fresh and not _screen.cards[1].is_fresh, "nobody begins fresh")
	_button("Switch").grab_focus()
	_expect(label.text.contains("fresh") and label.text.contains("hurt less") and label.text.contains("hits harder"), "Switch says what it does: %s" % label.text)
	await _expect_fits(label, size)

	_screen._chosen.emit(BattleAction.use_move(&"undertow"))
	await _until_menu()
	var struck := _find("Puddle uses Undertow.")
	var left := _find("The opponent's Clinker goes back.")
	var entered := _find("The opponent's Lantern comes in fresh.")
	_expect(struck >= 0 and struck < left and left < entered, "struck, back, and the next: %s" % _lines)
	_expect(rivals[0].current_hp < rivals[0].max_hp() and rivals[1].current_hp == rivals[1].max_hp(), "Clinker has taken it")
	_expect(_screen.cards[1].is_fresh and _tags(1).has("FRESH"), "the card says it: %s" % [_tags(1)])
	_expect(_screen.state.enemy_intent() != &"switch", "nobody is called back again")

	_screen._chosen.emit(BattleAction.switch_to(1))
	await _until_menu()
	_expect(_find("Button comes in fresh.") >= 0, "the player's as well: %s" % _lines)
	_expect(_screen.cards[0].is_fresh and _tags(0).has("FRESH"), "with the tag: %s" % [_tags(0)])
	for tag: Control in _screen.cards[0]._tags.get_children() + _screen.cards[1]._tags.get_children():
		_expect(root.get_visible_rect().encloses(tag.get_global_rect()), "%s is on the screen" % tag.get_global_rect())
	_button("Techniques").grab_focus()
	_expect(label.text.contains("Button is fresh"), "and Techniques says it: %s" % label.text)
	await _expect_fits(label, size)
	# Lantern may send it to sleep first. Then it is still fresh.
	while _find("Button uses Stump Bump.") < 0 and not friends[1].is_fainted():
		_expect(_screen.cards[0].is_fresh, "it stays fresh")
		_screen._chosen.emit(BattleAction.use_move(&"stump_bump"))
		await _until_menu()
	_expect(not friends[1].is_fainted(), "Button has struck")
	_expect(not _screen.cards[0].is_fresh and not _tags(0).has("FRESH"), "until its first technique")
	while _screen.visible:
		await _until_menu()
		if _screen.visible:
			_screen._chosen.emit(_screen.state.available_actions(0)[0] if not _screen.state.needs_replacement() else BattleAction.switch_to(0 if not friends[0].is_fainted() else 1))
			await process_frame


## Both lines are whole and inside the frame.
func _expect_fits(label: Label, size: Vector2i) -> void:
	await process_frame
	await process_frame
	var needed := label.get_line_count() * label.get_line_height()
	_expect(label.get_visible_line_count() == label.get_line_count() and needed <= label.size.y + 1, "%s: it fits: %s" % [size, label.text])


func _button(id: String) -> BattleButton:
	return _screen.menu.get_node(id)


func _tags(side: int) -> Array:
	return _screen.cards[side]._tags.get_children().filter(func(child: Node) -> bool: return child is Label).map(
		func(child: Label) -> String: return child.text
	)


func _find(line: String) -> int:
	for index in _lines.size():
		if _lines[index].begins_with(line):
			return index
	return -1


func _listen() -> void:
	var line := _screen._label_of(_screen._message).text
	if _screen._message.visible and (_lines.is_empty() or _lines[-1] != line):
		_lines.append(line)


func _until_menu() -> void:
	while _screen.visible and (_screen.menu.get_child_count() == 0 or _screen._settling > 0.0):
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
