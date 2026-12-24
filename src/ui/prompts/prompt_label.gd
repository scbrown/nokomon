class_name PromptLabel
extends Label
## A label that names keys and changes with the device: see Prompts.fill.

var _templates: Array[String] = ["", "", ""]


func _ready() -> void:
	add_to_group(Prompts.GROUP)


## One text for all devices, or other words for a gamepad and for touch.
func show_prompt(keys: String, gamepad := "", touch := "") -> void:
	_templates.assign([keys, gamepad, touch])
	refresh_prompts()


## A plain text instead, such as a warning.
func show_text(plain: String) -> void:
	show_prompt("")
	text = plain


func refresh_prompts() -> void:
	if not _templates[0].is_empty():
		text = Prompts.fill(_templates[0], _templates[1], _templates[2])
