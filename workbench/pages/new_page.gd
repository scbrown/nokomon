extends "res://workbench/pages/page.gd"
## Asks for a name, an affinity and a picture, and writes a new creature from them.

const Maker := preload("res://workbench/creature_maker.gd")

signal made(result: Maker.Made)

## Where it is written. A test takes another folder.
var root := "res://"
var species_name := LineEdit.new()
var picture := LineEdit.new()

var _affinities: Array[Button] = []
var _affinity := &""
var _answer: Label


func _init() -> void:
	super()
	add_words("What is it called?", &"BrassLabel")
	species_name.max_length = Maker.Checks.LONGEST_NAME
	species_name.custom_minimum_size.x = 360
	species_name.size_flags_horizontal = SIZE_SHRINK_BEGIN
	content.add_child(species_name)
	add_words("Which affinity?", &"BrassLabel")
	var grid := HFlowContainer.new()
	content.add_child(grid)
	for id: String in Maker.affinity_ids():
		var button := add_button(id, _choose.bind(StringName(id)), grid)
		button.custom_minimum_size.x = 132
		_affinities.append(button)
	add_words("Its picture: a .png with a clear background, looking left. Drop it on this window, or write where it is.", &"BrassLabel")
	picture.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_child(picture)
	add_button("MAKE IT", _make)
	_answer = add_words("It gets moves and numbers in the middle of the others. You can battle with it at once, and no file is written over.")


func _ready() -> void:
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		if is_visible_in_tree():
			picture.text = files[0]
	)


## It is no page about a creature.
func show_creature(_definition: CreatureDefinition) -> void:
	pass


func _choose(id: StringName) -> void:
	_affinity = id
	for button in _affinities:
		InventoryScreen.mark(button, button.text == id)


func _make() -> void:
	if _affinity.is_empty():
		_answer.text = "Choose an affinity first."
		return
	var result := Maker.make(species_name.text, _affinity, picture.text.strip_edges(), root)
	_answer.text = result.refusal if not result.refusal.is_empty() else "Written: %s" % ", ".join(result.files)
	if result.refusal.is_empty():
		made.emit(result)
