extends "res://workbench/pages/page.gd"
## Chooses against whom and at which levels to battle at once. The workbench runs it.

signal wanted(opponent: CreatureDefinition, own_level: int, its_level: int, place: StringName)

## See ExplorationWorld.battle_place().
const PLACES: Array[StringName] = [&"forest", &"town", &"farms", &"hollow"]
const LAST_LEVEL := 20

var own_level := 5
var its_level := 5
var opponent := 0
var place := 0
## What came of the last battle.
var result := ""


func _fill() -> void:
	var opponents := ContentCatalog.creatures()
	opponent = opponent % opponents.size()
	add_words("A wild battle in the game's own battle screen. No saved game is read or written, and nobody gets EXP.")
	_add_choice("%s, level" % creature.species_name, str(own_level), func(step: int) -> void: own_level = clampi(own_level + step, 1, LAST_LEVEL))
	_add_choice("Against", opponents[opponent].species_name, func(step: int) -> void: opponent = posmod(opponent + step, opponents.size()))
	_add_choice("at level", str(its_level), func(step: int) -> void: its_level = clampi(its_level + step, 1, LAST_LEVEL))
	_add_choice("Where", PLACES[place], func(step: int) -> void: place = posmod(place + step, PLACES.size()))
	var start := add_button("BATTLE", func() -> void: wanted.emit(opponents[opponent], own_level, its_level, PLACES[place]))
	start.name = "Battle"
	start.disabled = creature.battle_texture == null or opponents[opponent].battle_texture == null
	if start.disabled:
		add_words("Without a picture nobody can battle.")
	if not result.is_empty():
		add_words(result, &"BrassLabel")


func _add_choice(words: String, value: String, change: Callable) -> void:
	var line := add_line()
	var label := add_words(words, &"BrassLabel", line)
	label.size_flags_horizontal = SIZE_FILL
	label.custom_minimum_size.x = 260
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for step: int in [-1, 0, 1]:
		if step == 0:
			var shown := InventoryScreen.make_label(&"LargeLabel")
			shown.text = value
			shown.custom_minimum_size.x = 220
			shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.add_child(shown)
			continue
		var button := add_button("<" if step < 0 else ">", _change.bind(change, step), line)
		button.name = "Less" if step < 0 else "More"
		button.custom_minimum_size.x = 60


## The page is made anew, so the focus goes back to the same button.
func _change(change: Callable, step: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var at := content.get_path_to(focused) if focused != null and content.is_ancestor_of(focused) else NodePath()
	change.call(step)
	show_creature(creature)
	if not at.is_empty() and content.has_node(at):
		(content.get_node(at) as Control).grab_focus()
