extends "res://workbench/pages/page.gd"
## Its statistics from level 1 to 20 beside those of all others, and its growth, which can be
## changed here and written into its file.

const StatChart := preload("res://workbench/pages/stat_chart.gd")
const Maker := preload("res://workbench/creature_maker.gd")
const NAMES: Array[String] = ["Health", "Attack", "Defense", "Speed"]
const FIRST_LEVEL := 5

var _charts: Array[StatChart] = []
var _chart_rows: GridContainer
## One for each statistic, in the order of NAMES.
var growth_boxes: Array[SpinBox] = []
var growth_words: Label
var write_button: Button
var _title: Label
var _table: GridContainer
var _level := FIRST_LEVEL


func _fill() -> void:
	_charts.clear()
	var legend := add_line()
	_add_key(legend, StatChart.OWN, creature.species_name)
	_add_key(legend, StatChart.OTHERS, "each of the others")
	_chart_rows = GridContainer.new()
	_chart_rows.columns = NAMES.size()
	_chart_rows.add_theme_constant_override("h_separation", 9)
	content.add_child(_chart_rows)
	_fill_charts()
	_add_growth()
	_title = add_words("", &"BrassLabel")
	_table = GridContainer.new()
	_table.columns = NAMES.size() + 2
	_table.add_theme_constant_override("h_separation", 18)
	content.add_child(_table)
	_show_level(_level)


func _fill_charts() -> void:
	for child in _chart_rows.get_children():
		_chart_rows.remove_child(child)
		child.queue_free()
	_charts.clear()
	for called in NAMES:
		add_words(called, &"BrassLabel", _chart_rows)
	for index in NAMES.size():
		var others := []
		for other in _others():
			others.append(_values(other, index))
		var chart := StatChart.new(_values(creature, index), others)
		chart.level = _level
		chart.level_pointed_at.connect(_show_level)
		_chart_rows.add_child(chart)
		_charts.append(chart)


## What each statistic gains in ten levels. A change shows at once in the pictures and the
## battle; it is written into the file only when the sum is right.
func _add_growth() -> void:
	growth_boxes.clear()
	add_words("Growth in ten levels", &"BrassLabel")
	var line := add_line()
	for index in NAMES.size():
		var called := add_words(NAMES[index], &"Label", line)
		called.autowrap_mode = TextServer.AUTOWRAP_OFF
		called.size_flags_horizontal = SIZE_SHRINK_BEGIN
		called.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var box := SpinBox.new()
		box.min_value = 1
		box.max_value = CreatureDefinition.GROWTH_SUM
		box.value = creature.get(CreatureDefinition.GROWTHS[index])
		box.size_flags_vertical = SIZE_SHRINK_CENTER
		box.value_changed.connect(_change_growth.bind(index))
		line.add_child(box)
		growth_boxes.append(box)
	growth_words = add_words("")
	write_button = add_button("Write the growth into its file", write_growth)
	_show_growth()


func _change_growth(value: float, index: int) -> void:
	creature.set(CreatureDefinition.GROWTHS[index], int(value))
	_fill_charts()
	_show_level(_level)
	_show_growth()


func _show_growth() -> void:
	var sum := creature.growth_sum()
	var right := sum == CreatureDefinition.GROWTH_SUM
	growth_words.text = FieldJournal.growth_words(creature) if right else (
		"Together %d, and it has to be %d: take from one what you give another." % [sum, CreatureDefinition.GROWTH_SUM]
	)
	write_button.disabled = not right or creature.resource_path.is_empty()


## Into the file that the creature came from. False if the sum is wrong or the file cannot be written.
func write_growth() -> bool:
	var written := Maker.write_growth(creature.resource_path, creature.growth()) == OK
	growth_words.text = ("Written into %s. " % creature.resource_path.get_file() if written else "Not written. ") + FieldJournal.growth_words(creature)
	return written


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
	return [instance.max_hp(), instance.attack(), instance.defense(), int(BattleFighter.new(instance).speed())]
