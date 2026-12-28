extends SceneTree
## One lettering and one kind of frame: every screen takes both from the shared
## theme, the letters have whole pixels, and every text of the game fits its place.
##
## The texts are read from the source files, so a new line is measured as well.

const Tones := preload("res://tests/fixtures/tone_pack.gd")
const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const THEME := "res://src/ui/theme/game_theme.tres"
const LETTER_FOLDER := "res://assets/fonts/"
const NAME_LETTERS := (
	"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,;:!?'\"-+*/=()[]&%#@_<>"
	+ "ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿ"
	+ "ĀāĂăĄąĆćĊċČčĎďĐđĒēĖėĘęĚěĞğĠġĢģĦħĪīĮįİıĶķĹĺĻļĽľŁłŃńŅņŇňŌōŐőŒœŔŕŖŗŘřŚśŞşŠšŢţŤťŪūŮůŰűŲųŴŵŶŷŸŹźŻżŽžȘșȚțẞ"
	+ "¡¿«»„“”‘’…–—×°€£№"
)
## The height of a capital in screen pixels at 1280 x 720, which is what the smooth
## letters had that were here before: 18, 24, 28 and 40 points.
const CAPITALS := {"SmallLabel": 12.9, "Label": 17.2, "LargeLabel": 20.0, "HugeInkLabel": 28.6}
## Twelve letters are the longest name, and W is the widest letter.
const LONGEST_NAME := "WWWWWWWWWWWW"
const MOST_LINES := 4

var failures := 0
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_letters()
	_test_theme()
	root.size = Vector2i(640, 360)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", LONGEST_NAME)
	root.add_child(_main)
	await _settle()
	_main.world.set_player_input_enabled(false)
	await _test_portraits()
	await _test_talks()
	await _test_naming()
	await _test_listening()
	await _test_notices()
	await _test_satchel()
	await _test_party()
	await _test_journal()
	await _test_menus()
	await _test_battle()
	_check_looks(_main)
	_main.free()
	print("lettering: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_letters() -> void:
	var fonts := 0
	for file in ResourceLoader.list_directory(LETTER_FOLDER):
		if not file.ends_with(".fnt"):
			continue
		fonts += 1
		var font: FontFile = load(LETTER_FOLDER + file)
		var missing := ""
		for letter in NAME_LETTERS:
			if not font.has_char(letter.unicode_at(0)):
				missing += letter
		_expect(missing.is_empty(), "%s has every letter, not %s" % [file, missing])
		for text in _texts(["res://src"]):
			for letter in text:
				if letter.unicode_at(0) >= 32 and not font.has_char(letter.unicode_at(0)):
					_expect(false, "%s has no %s for '%s'" % [file, letter, text])
	_expect(fonts == 3, "three sizes of one font: %d" % fonts)
	_expect(FileAccess.file_exists("res://assets/fonts/OFL.txt"), "the licence lies beside the font")


func _test_theme() -> void:
	var theme := ThemeDB.get_project_theme()
	_expect(theme != null and theme.resource_path == THEME, "the project uses the shared theme")
	_expect(_is_whole(theme.default_font, theme.default_font_size, 2), "whole letters where nothing else is said")
	# The editor imports the pictures and fonts of a fresh checkout, and would look for
	# the theme's before they are there. scripts/build_game.sh stops at such errors.
	_expect(ProjectSettings.get_setting("gui/theme/custom.editor_hint", "none") == "", "the editor starts without the theme")
	for look: String in CAPITALS:
		var font: FontFile = theme.default_font if look == "Label" else theme.get_font("font", look)
		var size := theme.default_font_size if look == "Label" else theme.get_font_size("font_size", look)
		var glyph := font.get_glyph_index(font.fixed_size, "H".unicode_at(0), 0)
		var height := font.get_glyph_size(0, Vector2i(font.fixed_size, 0), glyph).y * size / font.fixed_size
		_expect(height >= CAPITALS[look], "%s: a capital of %s is not lower than before" % [look, height])
	var battle: FontFile = BattleArt.font()
	_expect(_is_whole(battle, BattleArt.TEXT_SIZE, 1), "whole letters in the battle")
	var capital := battle.get_glyph_size(0, Vector2i(battle.fixed_size, 0), battle.get_glyph_index(battle.fixed_size, "H".unicode_at(0), 0))
	_expect(capital.y * BattleArt.TEXT_SIZE / battle.fixed_size >= 8, "a capital in the battle is not lower than before: %s" % capital)


func _test_portraits() -> void:
	var box := _main.dialogue
	for window in [Vector2i(1280, 720), Vector2i(640, 360)]:
		root.size = window
		await _settle()
		var side := 144 if window.x == 1280 else 96
		for speaker: String in ["Doctor", "Mill keeper", "Milliner", "Corin Vale", LONGEST_NAME]:
			box.say(speaker, ["Hello."])
			await _settle()
			_expect(box._portrait_frame.visible and box._portrait.size == Vector2.ONE * side, "%s has a portrait of %d pixels" % [speaker, side])
			_answer()
	var plain := box.portrait_of(LONGEST_NAME)
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	_expect(box.portrait_of(LONGEST_NAME) != plain, "the familiar glows in its portrait, too")
	for speaker in ["", "Porter", "Old sluice", "Antlermoth"]:
		box.say(speaker, ["Hello."])
		await _settle()
		_expect(not box._portrait_frame.visible, "'%s' has none" % speaker)
		_answer()
	box.say("Doctor", ["Hello."])
	_answer()
	box.choose("Which?", ["One", "Two"])
	await _settle()
	_expect(not box._portrait_frame.visible, "nobody is shown beside a question")
	_answer()


## Every string of the world and the game that has words, beside a portrait, which
## leaves the least room.
func _test_talks() -> void:
	var box := _main.dialogue
	var texts := _texts(["res://src/world", "res://src/game", "res://src/main"])
	_expect(texts.size() > 150, "the texts are found: %d" % texts.size())
	for index in range(_main.session.party.size(), GameSession.MAX_PARTY_SIZE):
		_main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
	for creature in _main.session.party:
		creature.nickname = "Mothwickling"
	texts.append(load("res://src/world/features/closing.gd").thanks(_main.session))
	texts.append("Into the nests with you, %s. Warm water, clean moss and a little quiet." % ", ".join(
		_main.session.party.map(func(creature: CreatureInstance) -> String: return creature.nickname)
	))
	box.say("Doctor", ["Hello."])
	for text in texts:
		box._message.text = text
		await process_frame
		await process_frame
		_expect(box._message.get_line_count() <= MOST_LINES, "%d lines: %s" % [box._message.get_line_count(), text])
		_check_fit(box, text)
	_answer()
	box.choose("Which?", texts.filter(func(text: String) -> bool: return text.length() < 45).slice(0, 4))
	await _settle()
	_check_fit(box, "options")
	_answer()
	for text in texts:
		if text.length() < 45:
			var option := box._options.get_theme_font("font", "LargeLabel").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
			_expect(option.x < 900, "short enough for an option: %s" % text)


func _test_naming() -> void:
	_main.dialogue.ask("%s is your friend now. What will you call it?" % "Srmimilghel", LONGEST_NAME)
	await _settle()
	_check_fit(_main.dialogue, "asking for a name")
	_answer()
	var naming := NamingBox.new()
	_main.dialogue.get_parent().add_child(naming)
	naming.ask("What will you call it?", LONGEST_NAME, Familiar.portrait_of(""))
	await _settle()
	await _check_prompts(naming, "naming")
	_check_looks(naming)
	naming.free()


## What the very old ones show, with every word there is.
func _test_listening() -> void:
	var box: ListeningBox = _main.world.get_node("Listening")._box
	var longest: Array[StringName] = OldTalk.YEARS + ([&"line_open"] as Array[StringName])
	for word: String in ["Wait.", "After?", "Kept.", "Often.", "Again.", "Ahead.", "Last."]:
		box.show_pictures(Familiar.portrait_of("_glow_listen"), longest, word)
		box._word.modulate.a = 1.0
		await _settle()
		_check_fit(box, word)
		box._close()
	box.show_pictures(Familiar.portrait_of(""), longest, "Again.")
	await _settle()
	await _check_prompts(box, "listening")
	_check_looks(box)
	box._close()
	box.choose(Familiar.portrait_of(""), OldTalk.REPLIES, "After?")
	await _settle()
	await _check_prompts(box, "showing a picture")
	_check_looks(box)
	box._answered.emit(0)
	await _settle()


func _test_notices() -> void:
	var notice := _main.notice
	notice.show()
	notice.set_process(false)
	var sights := ContentCatalog.creatures().map(func(species: CreatureDefinition) -> String: return species.first_sight)
	for text: String in Array(_texts(["res://src/main", "res://src/game"])) + sights:
		notice.text = text
		notice._fit()
		await process_frame
		await process_frame
		# Twice as large in a small window, it may take twice as many rows.
		var rows := 2 * int(notice.scale.y)
		_expect(notice.get_line_count() <= rows and notice.get_global_rect().end.x <= 1280 - 24, "at most %d rows: %s" % [rows, text])
	notice.set_process(true)
	for device: Prompts.Device in Prompts.Device.values():
		Prompts.use_device(device, self)
		await _settle()
		_expect(_main.prompt.get_minimum_size().x <= 1280 - 48, "the line of help fits: %s" % _main.prompt.get_minimum_size())
	Prompts.use_device(Prompts.Device.KEYS, self)


## The names of keys and buttons are not of one length.
func _check_prompts(screen: Control, what: String) -> void:
	for device: Prompts.Device in Prompts.Device.values():
		Prompts.use_device(device, self)
		await _settle()
		_check_fit(screen, "%s, prompts for %s" % [what, Prompts.Device.keys()[device]])
	Prompts.use_device(Prompts.Device.GAMEPAD, self)
	for printed: Prompts.Gamepad in Prompts.Gamepad.values():
		Prompts.gamepad_used = printed
		call_group(Prompts.GROUP, &"refresh_prompts")
		await _settle()
		_check_fit(screen, "%s, prompts for %s" % [what, Prompts.Gamepad.keys()[printed]])
	Prompts.gamepad_used = Prompts.Gamepad.LETTERS
	Prompts.use_device(Prompts.Device.KEYS, self)


func _test_satchel() -> void:
	var satchel := _main.inventory
	for item in ContentCatalog.items():
		if satchel.item_quantity(item.id) == 0:
			satchel._model.add_item(item, 1)
	_main._open_inventory()
	for category in InventoryScreen.CATEGORIES:
		satchel._on_category_pressed(category)
		await _settle()
		for index in satchel._visible_entries.size():
			satchel._select_entry(index)
			await _settle()
			_check_fit(satchel, satchel._visible_entries[index].definition.display_name)
	await _check_prompts(satchel, "satchel")
	for step in StoryGuide.LINES:
		satchel.show_status(StoryGuide.LINES[step].replace("{name}", "Mothwickling"))
		await _settle()
		_check_fit(satchel, step)
	for text in _texts(["res://src/game/item_use.gd"], "Mothwickling"):
		satchel.show_status(text)
		await _settle()
		_check_fit(satchel, text)
	for text: String in [SaveStore.NOT_SAVED, SaveStore.OUTDATED]:
		satchel.show_status(text)
		await _settle()
		_check_fit(satchel, text)
	_main._close_inventory()


func _test_party() -> void:
	var screen := _main.party_screen
	var creature := _main.session.party[0]
	creature.nickname = LONGEST_NAME
	screen.open_party()
	await _settle()
	await _check_prompts(screen, "party")
	# A friend who can tend has one more action and words on its card.
	for has_tended: bool in [false, true]:
		_main.session.party[1].has_tended = has_tended
		screen.open_party()
		screen._cards[1].grab_focus()
		await _settle()
		_expect(screen._rows.size() == 5, "five actions")
		_check_fit(screen, "tending")
		_check_looks(screen)
	_main.session.party[1].has_tended = false
	for line in ["Mothwickling has tended and needs rest first.", "Whom does Mothwickling tend with Moss Poultice?", "Mothwickling tends Mothwickling: 99 HP restored.", "Mothwickling has fainted. Only rest helps now."]:
		screen._status.text = line
		await _check_prompts(screen, "tending")
	screen._select(0)
	screen._show_mode(PartyScreen.Mode.MOVES)
	var list := screen._rows[0].get_parent()
	for move in ContentCatalog.moves():
		screen._add_move_row(list, move, func() -> void: pass)
		screen._note.text = move.description
		screen._rows[-1].grab_focus()
		await _settle()
		_check_fit(screen, move.display_name)
		_check_looks(screen)
	screen.open_sanctuary()
	await _settle()
	_check_fit(screen, "sanctuary")
	_main._close_party()


## tests/test_field_journal.gd measures the full pages.
func _test_journal() -> void:
	_main.journal.open()
	await _check_prompts(_main.journal, "journal")
	for page in _main.journal.page_count():
		_main.journal.turn_to(page)
		await _settle()
		_check_fit(_main.journal, "journal, page %d" % page)
		_check_looks(_main.journal)
	_main.journal.hide()


func _test_menus() -> void:
	_main.pause.open()
	_main.pause._show_options(PauseMenu.LEAVE, "Save and Go to the Start Menu")
	for step in StoryGuide.LINES:
		_main.pause._hint.text = StoryGuide.LINES[step].replace("{name}", LONGEST_NAME)
		await _settle()
		_check_fit(_main.pause, "pause: " + step)
	# Two rows more with a voice in the game, under the longest hint.
	var folder := DirAccess.create_temp("nokomon_test_lettering")
	var pack := folder.get_current_dir().path_join("pack")
	Tones.write(pack, {String(Narration.lines().keys()[0]): 0.1})
	Sound.use_pack(SoundPack.open(pack))
	_main.pause._list._open_sound()
	_expect(_main.pause._list.has_option(SoundSettings.VOICE), "all four volumes")
	for step in StoryGuide.LINES:
		_main.pause._hint.text = StoryGuide.LINES[step].replace("{name}", LONGEST_NAME)
		await _settle()
		_check_fit(_main.pause, "sound in the pause menu: " + step)
	_main.pause._list._close_sound()
	_main.pause._resume()
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	menu._ask_to_start_over()
	await _settle()
	_check_fit(menu, "start menu")
	menu._show_first_page()
	menu._show_settings()
	menu._list._open_sound()
	await _settle()
	_check_fit(menu, "sound in the start menu")
	menu._list._close_sound()
	_check_fit(menu, "the settings")
	menu._list._open_sound()
	await _settle()
	_check_looks(menu)
	await _test_save_notices(menu)
	menu.free()
	Sound.use_pack(null)


## What the store says when a save does not load, as the start menu and then the game
## show it. The first goes on from an older copy; after the others there is no save, and
## no button to continue.
func _test_save_notices(menu: StartMenu) -> void:
	var store := menu.store
	var save := SaveData.new()
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, LONGEST_NAME)]
	save.region = ExplorationWorld.REGION_ID
	store.write(save)
	store.load_save()
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	menu._save = store.load_save()
	var notices: Array[String] = [store.notice]
	menu._show_first_page()
	await _settle()
	_check_fit(menu, "a damaged save")
	menu._save = null
	var others: Array[String] = _texts(["res://src/save/save_store.gd"]).filter(
		func(text: String) -> bool: return not text.contains(LONGEST_NAME)
	)
	for reason: String in ["could not be read", "is from a newer version", "has content this version does not know"]:
		others.append("Your save %s. It is kept as save.aside-10.json." % reason)
		others.append("Your save %s, so saving is off to protect it." % reason)
	for text in others:
		notices.append(text)
		store.notice = text
		menu._show_first_page()
		await _settle()
		_check_fit(menu, text)
	for text in notices:
		_main.notice.text = text
		_main.notice._fit()
		await _settle()
		_expect(_main.notice.get_line_count() <= 3 and _main.notice.get_global_rect().end.x <= 1280 - 24, "at most three rows: %s" % text)


## The boxes of the battle. What stands on its buttons is measured by
## tests/test_battle_screen.gd.
func _test_battle() -> void:
	var battle := _main.battle
	battle.show()
	battle._hint.show()
	battle._message.show()
	var hint := battle._label_of(battle._hint)
	for move in ContentCatalog.moves():
		if move.is_instinct:
			hint.text = "The opponent's Mothwickling is about to guard itself.\n%s: %s" % [move.display_name, move.description]
			await process_frame
			_check_lines(hint, move.display_name)
	var line := battle._label_of(battle._message)
	for text in _texts(["res://src/battle/battle_text.gd"], "Mothwickling"):
		line.text = "The opponent's " + text
		await process_frame
		_check_lines(line, text)
	for text: String in Telling.BATTLES.values():
		line.text = text
		await process_frame
		_check_lines(line, text)
	battle.hide()


# --- What is checked ---


## Everything that is visible on this screen lies in the window, and no words are cut.
func _check_fit(screen: Control, what: String) -> void:
	for label: Label in screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not label.text.is_empty():
			_check_lines(label, what)
	for button: Button in screen.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree() or button.text.is_empty():
			continue
		var style := button.get_theme_stylebox("normal")
		var room := button.size.x - style.content_margin_left - style.content_margin_right
		# A tag at the right takes some of the room.
		for child in button.get_children():
			if child is Label and child.theme_type_variation == &"TagLabel" and child.position.x > button.size.x / 2.0:
				room = child.position.x - style.content_margin_left
		var font := button.get_theme_font("font")
		var letters := button.get_theme_font_size("font_size")
		if button.autowrap_mode != TextServer.AUTOWRAP_OFF:
			# An answer in large letters may take two lines, if the button is high enough for them.
			var lines := font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, room, letters)
			var height := button.size.y - style.content_margin_top - style.content_margin_bottom
			_expect(lines.y <= height + 1.0, "%s: '%s' needs %d of %d high" % [what, button.text, lines.y, height])
			continue
		var words := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
		_expect(words.x <= room, "%s: '%s' takes %d of %d" % [what, button.text, words.x, room])
	for panel: PanelContainer in screen.find_children("*", "PanelContainer", true, false):
		if panel.is_visible_in_tree() and panel.find_parent("*ScrollContainer*") == null:
			_expect(root.get_visible_rect().encloses(panel.get_global_rect()), "%s: a frame at %s" % [what, panel.get_global_rect()])


func _check_lines(label: Label, what: String) -> void:
	_expect(label.get_visible_line_count() == label.get_line_count(), "%s: all lines of '%s'" % [what, label.text])
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var words := label.get_theme_font("font").get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
		_expect(words.x <= label.size.x, "%s: '%s' takes %d of %d" % [what, label.text, words.x, label.size.x])


## The letters come from the shared font at a whole multiple, and no frame is round.
func _check_looks(screen: Node) -> void:
	for control: Control in screen.find_children("*", "Control", true, false):
		var looks: Array[String] = []
		if control.get_parent() is ScrollContainer and control.name == "_focus":
			continue  # The engine's own, and never shown here.
		if control is Label:
			looks = ["normal"]
			var settings: LabelSettings = control.label_settings
			var font: Font = control.get_theme_font("font") if settings == null else settings.font
			var size: int = control.get_theme_font_size("font_size") if settings == null else settings.font_size
			# The view of the battle is shown at 2x.
			var least := 1 if _main.battle.is_ancestor_of(control) else 2
			_expect(_is_whole(font, size, least), "%s: letters of size %d" % [control.get_path(), size])
		elif control is Button:
			looks = ["normal", "hover", "pressed", "focus", "disabled"]
			if not _main.battle.is_ancestor_of(control):
				_expect(_is_whole(control.get_theme_font("font"), control.get_theme_font_size("font_size"), 2), "%s: letters" % control.get_path())
		elif control is LineEdit:
			looks = ["normal"]
			_expect(_is_whole(control.get_theme_font("font"), control.get_theme_font_size("font_size"), 2), "%s: letters" % control.get_path())
		elif control is PanelContainer:
			looks = ["panel"]
		for look in looks:
			var style := control.get_theme_stylebox(look) as StyleBoxFlat
			_expect(style == null or style.corner_radius_top_left == 0, "%s: %s is a pixel frame" % [control.get_path(), look])


func _is_whole(font: Font, size: int, least: int) -> bool:
	var file := font as FontFile
	return (
		file != null and file.resource_path.begins_with(LETTER_FOLDER) and file.fixed_size > 0
		and size % file.fixed_size == 0 and size >= file.fixed_size * least
	)


# --- The texts ---


## Every string with words in the scripts of these places, with names and numbers in it.
func _texts(places: Array[String], given_name := LONGEST_NAME) -> Array[String]:
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var found: Array[String] = []
	for path in _scripts(places):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#") or line.contains("preload(") or line.contains("assert("):
				continue
			for result in literal.search_all(line):
				var text := result.get_string(1).c_unescape()
				if not text.contains(" ") or text == text.to_upper() or text.begins_with("res://"):
					continue
				text = text.replace("{name}", given_name).replace("%s", given_name).replace("%d", "99")
				if not found.has(text):
					found.append(text)
	return found


func _scripts(places: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for place in places:
		if place.ends_with(".gd"):
			result.append(place)
			continue
		for file in ResourceLoader.list_directory(place):
			if file.ends_with("/") or file.ends_with(".gd"):
				result.append_array(_scripts([place.path_join(file.trim_suffix("/"))]))
	return result


# --- Helpers ---


## Moves on, or takes the first option.
func _answer() -> void:
	_main.dialogue._answered.emit(0)


func _settle() -> void:
	for frame in 3:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
