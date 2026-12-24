extends "res://workbench/pages/page.gd"
## Its statistics from level 1 to 20 beside those of all others.

const StatChart := preload("res://workbench/pages/stat_chart.gd")
const NAMES: Array[String] = ["Health", "Attack", "Defense", "Speed"]
const FIRST_LEVEL := 5

var _charts: Array[StatChart] = []
var _title: Label
var _table: GridContainer
var _level := FIRST_LEVEL


func _fill() -> void:
	_charts.clear()
	var legend := add_line()
	_add_key(legend, StatChart.OWN, creature.species_name)
	_add_key(legend, StatChart.OTHERS, "each of the others")
	var rows := GridContainer.new()
	rows.columns = NAMES.size()
	rows.add_theme_constant_override("h_separation", 9)
	content.add_child(rows)
	for called in NAMES:
		add_words(called, &"BrassLabel", rows)
	for index in NAMES.size():
		var others := []
		for other in _others():
			others.append(_values(other, index))
		var chart := StatChart.new(_values(creature, index), others)
		chart.level_pointed_at.connect(_show_level)
		rows.add_child(chart)
		_charts.append(chart)
	_title = add_words("", &"BrassLabel")
	_table = GridContainer.new()
	_table.columns = NAMES.size() + 2
	_table.add_theme_constant_override("h_separation", 18)
	content.add_child(_table)
	_show_level(_level)


func _add_key(line: Control, color: Color, words: String) -> void:
	var key := ColorRect.new()
	key.color = color
	key.custom_minimum_size = Vector2(24, 4)
	key.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(key)
	var label := InventoryScreen.make_label(&"Label")
	label.text = words
	line.add_child(label)


func _show_level(level: int) -> void:
	_level = level
	for chart in _charts:
		chart.level = level
	_title.text = "At level %d. Point at a level in a picture above to see another." % level
	for child in _table.get_children():
		_table.remove_child(child)
		child.queue_free()
	for words: String in ["Name"] + NAMES + ["EXP to the next level"]:
		add_words(words, &"SmallBrassLabel", _table)
	for one: CreatureDefinition in [creature] + _others():
		var look := &"BrassLabel" if one == creature else &"Label"
		add_words(one.species_name, look, _table)
		for value in numbers_at(one, level):
			add_words(str(value), look, _table)
		add_words(str(CreatureInstance.new(one, level).experience_to_next_level()), look, _table)


func _others() -> Array:
	return ContentCatalog.creatures().filter(func(other: CreatureDefinition) -> bool: return other.id != creature.id)


func _values(one: CreatureDefinition, index: int) -> Array[int]:
	var result: Array[int] = []
	for level in range(1, StatChart.LAST_LEVEL + 1):
		result.append(numbers_at(one, level)[index])
	return result


## In the order of NAMES, as a battle counts them.
static func numbers_at(one: CreatureDefinition, level: int) -> Array[int]:
	var instance := CreatureInstance.new(one, level)
	return [instance.max_hp(), one.attack + level, one.defense + level, int(BattleFighter.new(instance).speed())]
