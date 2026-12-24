extends Control
## The workbench for whoever makes creatures: see one, check it, and try it in a battle.
## Start it from the editor (F6 on workbench.tscn) or with
##
##     godot --path . res://workbench/workbench.tscn
##     godot --path . res://workbench/workbench.tscn -- mossling
##
## It is a tool for the desktop, reads and writes no saved game, and is not in the
## exported game. How to add a creature: docs/book/src/making/new-creature.md.

const Checks := preload("res://workbench/creature_checks.gd")
const Maker := preload("res://workbench/creature_maker.gd")
const NewPage := preload("res://workbench/pages/new_page.gd")
const BattlePage := preload("res://workbench/pages/battle_page.gd")
const PAGES: Dictionary[String, Script] = {
	"LOOKS": preload("res://workbench/pages/looks_page.gd"),
	"OUTFITS": preload("res://workbench/pages/outfit_page.gd"),
	"NUMBERS": preload("res://workbench/pages/numbers_page.gd"),
	"MOVES": preload("res://workbench/pages/moves_page.gd"),
	"BATTLE": BattlePage,
}
const NEW := "NEW"
## Rows of the list of problems that are seen at once.
const MOST_LINES := 5
const LINE_HEIGHT := 28
const RESULTS: Dictionary[StringName, String] = {
	&"won": "won", &"lost": "lost", &"withdrawn": "withdrew", &"befriended": "made a friend",
}
const TREAT := &"moss_biscuit"

## The page and the creature that are shown. A file that does not load is no creature.
var page := "LOOKS"
var creature: CreatureDefinition
var battle: BattleScreen

## Files that do not load -> what is wrong with them.
var _broken: Dictionary[String, Array] = {}
## Creature ID or broken file -> its row.
var _rows: Dictionary[String, Button] = {}
var _tabs: Dictionary[String, Button] = {}
var _pages: Dictionary[String, Control] = {}
var _list: VBoxContainer
var _title: Label
var _problems_title: Label
var _problems: VBoxContainer
var _note: PanelContainer
var _place: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	_load_creatures()
	var words := OS.get_cmdline_user_args()
	var first := StringName(words[0]) if not words.is_empty() else &""
	open(first if ContentCatalog.creature(first) != null else ContentCatalog.creatures()[0].id)


# --- Creatures ---


## Reads all creatures anew, also those whose pictures the editor has not imported yet.
func _load_creatures() -> void:
	ContentCatalog._folders.erase("creatures")
	# Whoever loads here stays in the cache until the catalog has taken it.
	var loaded := _load_folder(ContentCatalog.DATA_FOLDER + "creatures/")
	_fill_list()
	loaded.clear()


## ID -> creature. What the catalog cannot take goes to the broken files.
func _load_folder(folder: String) -> Dictionary[StringName, CreatureDefinition]:
	_broken.clear()
	var loaded: Dictionary[StringName, CreatureDefinition] = {}
	var files := ResourceLoader.list_directory(folder)
	files.sort()
	for file in files:
		if file.get_extension() != "tres":
			continue
		var definition := Maker.open(folder + file)
		if definition == null:
			_broken[folder + file] = Checks.missing_files(folder + file)
		elif loaded.has(definition.id):
			# Easily forgotten in a copy.
			_broken[folder + file] = ["its ID is '%s', like that of %s; an ID is the name of the file" % [
				definition.id, loaded[definition.id].resource_path.get_file(),
			]]
		else:
			loaded[definition.id] = definition
	return loaded


func _fill_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	for one in ContentCatalog.creatures():
		_add_row(one.id, one.species_name, Checks.problems(one).size(), open.bind(one.id))
	for path in _broken:
		_add_row(path, path.get_file(), maxi(1, _broken[path].size()), _open_broken.bind(path))


func _add_row(key: String, words: String, problems: int, pressed: Callable) -> void:
	var row := Button.new()
	row.theme_type_variation = &"RowButton"
	row.text = words
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.custom_minimum_size.y = 42
	row.pressed.connect(pressed)
	_list.add_child(row)
	_rows[key] = row
	if problems > 0:
		var tag := InventoryScreen.make_tag()
		tag.text = str(problems)
		row.add_child(tag)


## Shows this creature on the present page.
func open(id: StringName) -> void:
	show_creature(ContentCatalog.creature(id))


## Also one that is not in the catalog.
func show_creature(definition: CreatureDefinition) -> void:
	creature = definition
	_show_problems(Checks.problems(creature))
	open_page("LOOKS" if page == NEW else page)


## A file that Godot cannot load has no picture and no numbers, only its problems.
func _open_broken(path: String) -> void:
	creature = null
	_mark_row(path)
	_note.show()
	_title.text = path.get_file()
	_show_problems(_broken[path] if not _broken[path].is_empty() else ["Godot cannot read this file; its output says why"])
	for key in _pages:
		_pages[key].hide()


func _mark_row(key: String) -> void:
	for other in _rows:
		InventoryScreen.mark(_rows[other], other == key)


func _show_problems(problems: Array) -> void:
	for child in _problems.get_children():
		_problems.remove_child(child)
		child.queue_free()
	_problems_title.text = "Nothing is wrong or missing." if problems.is_empty() else "Wrong or missing: %d" % problems.size()
	for problem: String in problems:
		var line := InventoryScreen.make_label(&"InkLabel")
		line.text = "- " + problem
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_problems.add_child(line)
	var scroll := _problems.get_parent() as Control
	scroll.visible = not problems.is_empty()
	scroll.custom_minimum_size.y = mini(problems.size(), MOST_LINES) * LINE_HEIGHT


# --- Pages ---


func open_page(next: String) -> void:
	# A file that does not load has no pages.
	if creature == null and next != NEW:
		return
	page = next
	# The form is about nobody who is there already.
	_note.visible = next != NEW
	_title.text = "A new creature" if next == NEW else creature.species_name
	_mark_row("" if next == NEW else String(creature.id))
	for key in _pages:
		_pages[key].visible = key == next
		InventoryScreen.mark(_tabs[key], key == next)
	_pages[next].show_creature(creature)


func _on_made(made: Maker.Made) -> void:
	_load_creatures()
	if ContentCatalog.creature(made.id) != null:
		page = "LOOKS"
		open(made.id)


# --- Battle ---


## The real battle screen, with two creatures that belong to nobody.
func fight(opponent: CreatureDefinition, own_level: int, its_level: int, place: StringName) -> void:
	var party: Array[CreatureInstance] = [CreatureInstance.new(creature, own_level)]
	var against: Array[CreatureInstance] = [CreatureInstance.new(opponent, its_level)]
	var satchel := InventoryModel.new()
	satchel.add_item(ContentCatalog.item(TREAT), 5)
	var result: StringName = await battle.fight(party, against, BattleState.Kind.WILD, satchel, place)
	var battle_page: BattlePage = _pages["BATTLE"]
	battle_page.result = "The last battle: %s at level %d %s against %s at level %d, with %d of %d health left." % [
		party[0].definition.species_name, own_level, RESULTS[result], opponent.species_name, its_level,
		party[0].current_hp, party[0].max_hp(),
	]
	open_page("BATTLE")
	(battle_page.content.get_node("Battle") as Button).grab_focus()


# --- Building ---


func _build() -> void:
	var back := PanelContainer.new()
	back.theme_type_variation = &"WindowFrame"
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	back.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 230
	body.add_child(left)
	_add_tab(left, NEW, "NEW CREATURE")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(right)
	var head := HBoxContainer.new()
	right.add_child(head)
	_title = InventoryScreen.make_label(&"TitleBrassLabel")
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	for key in PAGES:
		_add_tab(head, key, key)
	_place = PanelContainer.new()
	_place.theme_type_variation = &"LeatherFrame"
	_place.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_place)
	for key in PAGES:
		_add_page(key, PAGES[key].new())
	_add_page(NEW, NewPage.new())
	(_pages["BATTLE"] as BattlePage).wanted.connect(fight)
	(_pages[NEW] as NewPage).made.connect(_on_made)

	_note = PanelContainer.new()
	_note.theme_type_variation = &"NoteFrame"
	right.add_child(_note)
	var lines := VBoxContainer.new()
	_note.add_child(lines)
	_problems_title = InventoryScreen.make_label(&"LargeInkLabel")
	lines.add_child(_problems_title)
	var problems := ScrollContainer.new()
	problems.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lines.add_child(problems)
	_problems = VBoxContainer.new()
	_problems.size_flags_horizontal = SIZE_EXPAND_FILL
	_problems.add_theme_constant_override("separation", 0)
	problems.add_child(_problems)

	battle = load("res://src/battle/battle_screen.tscn").instantiate()
	add_child(battle)


func _add_tab(parent: Control, key: String, words: String) -> void:
	var tab := Button.new()
	tab.text = words
	tab.custom_minimum_size.y = 48
	tab.pressed.connect(open_page.bind(key))
	parent.add_child(tab)
	_tabs[key] = tab


func _add_page(key: String, content: Control) -> void:
	content.hide()
	_place.add_child(content)
	_pages[key] = content
