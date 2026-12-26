extends Node
## Plays the story of Nokomon by itself. play_story.py adds this script to a
## finished build as an autoload, from outside: nothing of it is in the game. The
## build then starts as it does for everybody, and this waits for its main scene.
##
## What it does goes out as lines "play: {json}" in the log, pictures included,
## because that works the same on a desktop and in a browser. The setting
## play/order says what to play:
##
##     part       story, restart, other or path, see story.gd
##     way        all steps, or where the hints lead: hints or badly, see story.gd
##     broken     a step during which no key arrives, to see that it is noticed
##     until      the last steps to play: whichever of them comes first
##     state      for restart: the state the game must still be in
##     save       a save to start from
##     closes     true when the game is closed once in the middle, see story.gd
##     from       the first step to play; `carry` has what the steps before it left behind
##     answer     for path and restart: what is decided about the old path
##     leave_out  steps that are not played
##     gamepad    true to play with a gamepad alone instead of the keys
##     touch      true to play with fingers alone

const Hands := preload("hands.gd")
const PadHands := preload("pad_hands.gd")
const TouchHands := preload("touch_hands.gd")
const BattleMind := preload("battle_mind.gd")
const Story := preload("story.gd")

var order: Dictionary
var save_path := "user://save.json"
var hands: Hands
var mind: BattleMind
var story: Story
var battles: Array[Dictionary] = []
var _step := ""
## Findings already reported, so that each comes once.
var _known: Dictionary[String, bool] = {}
var _pictures := 0
## What has a picture of the closing scene.
var _shown: Dictionary[String, bool] = {}
## The game as it was when it was left for the start menu.
var _left_as := ""
var _party: PackedStringArray = []


## The main scene comes after the autoloads, so a save laid down here is the one
## it continues from.
func _ready() -> void:
	if not ProjectSettings.has_setting("play/order"):
		return  # A test gives the orders itself.
	order = JSON.parse_string(ProjectSettings.get_setting("play/order"))
	if order.get("way", "") == Story.PATHS and order.part == "path":
		_begin_after_the_story()
	elif order.get("way", "") == Story.FULL and order.part == "full":
		_begin_after_the_decisions()
	elif order.has("save"):
		FileAccess.open(save_path, FileAccess.WRITE).store_string(order.save)
	if order.part == "full":
		_decide_the_hollow()
	_play.call_deferred()


## A save from the end of the story, for whoever only wants to see the old path.
func _begin_after_the_story() -> void:
	var session := GameSession.new()
	for fact: StringName in [&"adaptation_glow", &"adaptation_burrow", &"den_found", &"adaptation_track", &"shelter_open", &"brackenewt_joined", &"rival_beaten", &"guardian_calmed"]:
		session.world_state.set_fact(fact, true)
	session.world_state.set_fact(&"familiar_name", Story.FAMILIAR_NAME)
	session.world_state.set_fact(WaterDecision.FACT, order.water)
	for species: StringName in [&"brackenewt", &"mossling", &"cindervole"]:
		session.party.append(CreatureInstance.new(ContentCatalog.creature(species), 10))
	session.player_position = Vector2(430, 500)
	SaveStore.new(save_path).write(session._make_save())


## The play does not go to the caps in the Hollow yet. So whoever comes to the full match has
## decided them as the save says, or by their sleep.
func _decide_the_hollow() -> void:
	var store := SaveStore.new(save_path)
	var save := store.load_save()
	if save == null or HollowDecision.made(save.world) != HollowDecision.UNDECIDED:
		return
	var day := int(save.world.get_fact(WorldClock.DAY_FACT, 1))
	HollowDecision.make(save.world, HollowDecision.SLEEP, day)
	for fact: StringName in [HollowDecision.GATHERER_HEARD, HollowDecision.DOCTOR_HEARD, HollowDecision.CROWN_SEEN]:
		save.world.set_fact(fact, true)
	store.write(save)


## A save after all three decisions, with six friends at the level that they have by then.
func _begin_after_the_decisions() -> void:
	order.water = WaterDecision.POOL
	_begin_after_the_story()
	var store := SaveStore.new(save_path)
	var save := store.load_save()
	PathDecision.make(save.world, PathDecision.LANE)
	for species: StringName in [&"ampust", &"gloamoth", &"srmimilghel"]:
		save.party.append(CreatureInstance.new(ContentCatalog.creature(species), 10))
	store.write(save)


func _play() -> void:
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
		await get_tree().process_frame
	# Drawing is what takes the time, and only the pictures need it. The game's
	# steps are the same with and without.
	RenderingServer.render_loop_enabled = false
	# Then every one is drawn, even when nothing has changed since the last.
	OS.low_processor_usage_mode = false
	if ResourceLoader.exists("res://tests/play/player.gd"):
		report({"finding": "the build holds the test code", "step": "start"})
	await play_steps()
	report({"end": order.part, "seconds": hands.frames * Hands.FRAME, "state": state(), "save": FileAccess.get_file_as_string(save_path), "carry": story.carry()})


## Play the part that the order names, from the start menu that is open.
func play_steps() -> void:
	hands = _hands()
	mind = BattleMind.new(hands)
	story = Story.new(self)
	hands.on_battle = _fight
	hands.on_seen = _on_seen
	hands.on_mark = _on_mark
	hands.on_glance = look_for_covered_words
	hands.on_unmarked = func() -> void: await find("nothing showed that something here would answer")
	mind.on_line = func() -> void: await look_for_cut_text(hands.main.battle)
	mind.is_careless = order.get("way", "") == Story.BADLY
	if not mind.is_careless:
		hands.on_move_choice = _choose_move
	await hands.wait(0.5)
	story.take_up(order.get("carry", {}))
	var steps := story.steps(order.part).filter(func(step: Dictionary) -> bool: return not step.id in order.get("leave_out", []))
	if order.has("from"):
		while steps[0].id != order.from:
			steps.remove_at(0)
	report({"steps": steps.map(func(step: Dictionary) -> Array: return [step.id, step.title])})
	var until: Variant = order.get("until", [])
	for step: Dictionary in steps:
		await _run(step)
		if step.id in (until if until is Array else [until]):
			break


func _hands() -> Hands:
	if order.get("gamepad", false):
		return PadHands.new(get_tree())
	return TouchHands.new(get_tree()) if order.get("touch", false) else Hands.new(get_tree())


func _run(step: Dictionary) -> void:
	_step = step.id
	var started := hands.frames
	var battles_before := battles.size()
	var pictures_before := _pictures
	var result := "skipped"
	var note: String = step.missing.call()
	if note.is_empty() and not hands.dead_end.is_empty():
		note = "not tried, because the game is stuck"
	if note.is_empty():
		for id: String in step.needs:
			if story.results.get(id) != "done":
				note = "not tried, because '%s' is not done" % id
	if note.is_empty():
		hands.deadline = hands.frames + roundi(step.limit / Hands.FRAME)
		hands.are_tied = _step == order.get("broken", "")
		hands.answers = []
		hands.names = []
		story.remark = ""
		note = await step.run.call()
		hands.let_go()
		result = "done" if note.is_empty() else "failed"
		if result == "done" and _pictures == pictures_before:
			await take()
		if result == "failed":
			if not hands.dead_end.is_empty():
				note = hands.dead_end
				await find("dead end: " + note)
			elif hands.is_late():
				note += " (after %d s)" % step.limit
			await take("failed")
		hands.are_tied = false
		hands.answers = []
		hands.deadline = hands.frames + roundi(60 / Hands.FRAME)
		# A talk that has just begun belongs to the next step, unless this one failed.
		if hands.main != null and (result == "failed" or hands.screen() in [&"party", &"satchel", &"journal"]):
			await hands.finish_talking()
		if result == "done":
			note = story.remark
	story.results[_step] = result
	var hint := ""
	if hands.main != null:
		var session := hands.main.session
		_party = session.party.map(func(creature: CreatureInstance) -> String:
			return "%s (%s) %d" % [creature.nickname, creature.definition.species_name, creature.level]
		)
		hint = StoryGuide.line(session.party, session.world_state)
	report({
		"step": _step, "title": step.title, "result": result, "note": note,
		"seconds": (hands.frames - started) * Hands.FRAME, "battles": battles.size() - battles_before,
		"party": _party, "hint": hint,
	})
	_step = ""


func report(what: Dictionary) -> void:
	print("play: ", JSON.stringify(what))


## Something that is wrong or feels wrong, with the place and a picture.
func find(what: String) -> void:
	if _known.has(what):
		return
	_known[what] = true
	var name := "finding-%02d" % _known.size()
	var place := str(hands.world.player.position.round()) if hands.main != null else "the start menu"
	report({"finding": what, "step": _step, "at": place, "picture": name})
	await _take_as(name)


## A picture of the running game as it is now.
func take(moment := "") -> void:
	_pictures += 1
	await _take_as(_step + ("-" + moment if not moment.is_empty() else ""))


## A picture that was seen earlier in this step.
func show_picture(moment: String, image: Image) -> void:
	_pictures += 1
	report({"picture": _step + "-" + moment, "step": _step, "png": Marshalls.raw_to_base64(image.save_png_to_buffer())})


func _take_as(name: String) -> void:
	report({"picture": name, "step": _step, "png": Marshalls.raw_to_base64((await see()).save_png_to_buffer())})


func see() -> Image:
	RenderingServer.render_loop_enabled = true
	for index in 3:
		await hands.frame()
	await RenderingServer.frame_post_draw
	var image := get_tree().root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	return image


## Everything that a save should keep.
func state() -> String:
	if hands.main == null:
		return _left_as
	var session: GameSession = hands.main.session
	session.player_position = hands.world.player.position
	return JSON.stringify(session._make_save().encode(), "", true)


## The player goes to the start menu, which ends the game that is running.
func leave_game(was: String) -> void:
	_left_as = was
	hands.enter(null)


func _fight() -> void:
	var started := hands.frames
	var battle := await mind.fight(story.goal)
	battle.seconds = roundi((hands.frames - started) * Hands.FRAME)
	battle.step = _step
	battles.append(battle)
	report({"battle": battle})


## One picture is enough.
func _on_mark() -> void:
	if not _shown.has("mark"):
		_shown["mark"] = true
		await take("mark")


## With every new text or screen outside battle.
func _on_seen() -> void:
	await look_for_cut_text()
	if _step == "evolve" and hands.visible_words().contains(" became a "):
		await take("became")
	# The closing scene has one picture for the town, the pool and the party.
	if _step.begins_with("decide") and hands.main.dialogue.has_node("../Closing"):
		var what: String = hands.main.dialogue._speaker.text
		if not _shown.has(_step + what):
			_shown[_step + what] = true
			await take("closing-" + ("party" if what.is_empty() else what.to_lower().replace(" ", "-")))


## Take the new move if it hits harder than the weakest one, and keep an
## Instinct that heals.
func _choose_move(options: PackedStringArray) -> int:
	var text: String = hands.main.dialogue._message.text
	var learned: MoveDefinition
	for move in ContentCatalog.moves():
		if text.contains("learned %s," % move.display_name):
			learned = move
	if learned == null:
		return 0
	if _step == "learn_move":
		await take("learned")
	var weakest := 0
	var weakest_power := learned.power
	for index in range(1, options.size()):
		for move in ContentCatalog.moves():
			if options[index] != "Replace " + move.display_name:
				continue
			if learned.is_instinct:
				return index if BattleMind.heal_part(learned) > BattleMind.heal_part(move) else 0
			if move.power < weakest_power:
				weakest = index
				weakest_power = move.power
	return weakest


## Words that do not fit where they stand, on whatever is shown now.
func look_for_cut_text(under: Node = get_tree().root) -> void:
	for control: Control in under.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button) or control.text.is_empty():
			continue
		var problem := _cut(control)
		if not problem.is_empty():
			await find("text cut off (%s): \"%s\"" % [problem, control.text.replace("\n", " ")])


## Words on the world with a button, the line with the keys or the notice over them.
func look_for_covered_words() -> void:
	var found := covered_words()
	if not found.is_empty():
		await find(found)


## The first of them, and what lies over it, or nothing. It asks nothing of the game but
## what is on the screen.
func covered_words() -> String:
	var main := hands.main
	var over: Array[Control] = [main.notice, main.prompt, main.touch_controls._ring]
	over.append_array(main.touch_controls._buttons.values())
	for label: Label in main.world.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var area := _words_in(label)
		for cover in over:
			if cover.is_visible_in_tree() and cover.get_global_rect().intersects(area):
				return "text covered by %s: \"%s\"" % [_name_of(cover), label.text]
	return ""


func _name_of(cover: Control) -> String:
	var buttons := hands.main.touch_controls._buttons
	for action in buttons:
		if buttons[action] == cover:
			return "the button for %s" % action
	return "the ring" if cover == hands.main.touch_controls._ring else "the " + String(cover.name).to_lower()


## Where the letters of a label in the middle of its lines are on the screen.
func _words_in(label: Label) -> Rect2:
	var font := label.get_theme_font("font") if label.label_settings == null else label.label_settings.font
	var font_size := label.get_theme_font_size("font_size") if label.label_settings == null else label.label_settings.font_size
	var width := label.size.x if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var needed := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size)
	var left := (label.size.x - needed.x) / 2.0 if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0
	return label.get_global_transform_with_canvas() * Rect2(Vector2(left, 0), needed)


func _cut(control: Control) -> String:
	var area := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	var scroll := control.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll == null and not get_tree().root.get_visible_rect().grow(1).encloses(area) and not _is_in_world(control):
		return "outside the screen"
	var font := control.get_theme_font("font")
	var font_size := control.get_theme_font_size("font_size")
	if control is Label and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var lines: int = control.get_line_count()
		var needed: float = lines * control.get_line_height() + (lines - 1) * control.get_theme_constant("line_spacing")
		return "%d lines need %d, there are %d" % [lines, needed, control.size.y] if needed > control.size.y + 2 else ""
	var is_trimmed: bool = control.clip_text or control.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
	if not is_trimmed:
		return ""
	var room := control.size.x
	if control is Button:
		room -= control.get_theme_stylebox("normal").get_minimum_size().x
	var width := 0.0
	for line: String in control.text.split("\n"):
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return "needs %d, has %d" % [width, room] if width > room + 1 else ""


## Signs in the world may well be partly out of sight.
func _is_in_world(control: Control) -> bool:
	return hands.world != null and hands.world.is_ancestor_of(control)
