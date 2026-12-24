class_name BattleButton
extends Button
## A framed button. The mouse moves the focus, so only one is ever lit.

## Explains the button while it has the focus.
var hint := ""
## Everything on it is added here.
var content := Control.new()

var _gem: TextureRect


## `look` is one of the four commands, whose frames differ in color.
func _init(id: String, look: String, rect: Rect2) -> void:
	name = id
	position = rect.position
	size = rect.size
	for state: String in ["normal", "hover"]:
		add_theme_stylebox_override(state, BattleArt.button_style("button_" + look))
	for state: String in ["focus", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, BattleArt.button_style("button_%s_focus" % look))
	add_theme_stylebox_override("disabled", BattleArt.button_style("button_%s_disabled" % look))
	content.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(content)
	_gem = BattleArt.picture(self, BattleArt.texture("focus_gem"), Vector2(roundf(size.x / 2) - 8, size.y - 6))
	_gem.hide()
	focus_entered.connect(_gem.show)
	focus_exited.connect(_gem.hide)
	mouse_entered.connect(_on_mouse_entered)


func set_usable(usable: bool) -> void:
	disabled = not usable
	focus_mode = FOCUS_ALL if usable else FOCUS_NONE
	content.modulate.a = 1.0 if usable else 0.5


func _on_mouse_entered() -> void:
	if not disabled:
		grab_focus()
