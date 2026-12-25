class_name BattleArt
extends RefCounted
## The parts of the battle interface: pictures, frames and letters. Everything is
## placed in a view of 640 x 360 pixels that the screen shows at 2x.

const FOLDER := "res://assets/gen/battle/"
## Strips of 32 x 32 pictures, as large as a common creature.
const EFFECT_FOLDER := "res://assets/gen/effects/"
## Kinds of BattleEvent that never have an effect, and what shows them instead.
const WITHOUT_EFFECT: Dictionary[StringName, String] = {
	&"entered": "the creature leaps in and lands",
	&"left": "the creature walks out",
	&"move": "the creature strikes or shows its Instinct, and what it does follows",
	&"status_ended": "the tag goes from its card",
	&"counter_ready": "the creature holds still, in its waiting stance if it has one",
	&"offered": "the creature hops, or the line says what it needs",
}
const CREAM := Color("#f0e2bd")
const INK := Color("#172422")
const MINT := Color("#a4d6ad")
const BRASS := Color("#d2a44f")
## Half of what it is elsewhere, because the view is shown at 2x.
const TEXT_SIZE := 10
## What a frame keeps when it is stretched: left, top, right, bottom.
const MARGINS: Dictionary[String, Array] = {
	"button": [10, 10, 26, 28],
	"card_opponent": [10, 10, 26, 28],
	"card_player": [10, 10, 30, 36],
	"status_tag": [6, 6, 6, 6],
	"hp_trough": [4, 4, 4, 4],
	"hp_fill": [2, 2, 2, 2],
}


static func texture(id: String) -> Texture2D:
	return load(FOLDER + id + ".png")


static func affinity_texture(affinity: StringName) -> Texture2D:
	return texture("affinity_" + String(affinity).to_lower())


## The effect that shows this event, or "" if it has none.
static func effect_of(event: BattleEvent) -> String:
	var data := event.data
	match event.kind:
		&"damage":
			var move := ContentCatalog.move(data.cause)
			# Without a move, a status takes the HP.
			return "status_" + data.cause if move == null else "affinity_" + String(move.affinity).to_lower()
		&"heal":
			return "heal" if data.amount > 0 else ""
		&"recovering", &"welcome_ready":
			return "heal"
		&"stage":
			if data.change == 0:
				return ""
			return "stat_up" if data.change > 0 else "stat_down"
		&"counter_charged", &"hurrying":
			return "stat_up"
		&"status", &"missed":
			return "status_" + data.status
		&"status_blocked":
			# Without a trait, another status is in the way.
			return "guard" if not data.trait.is_empty() else ""
		&"guarded":
			return "guard"
		&"fainted":
			return "faint"
		&"ended":
			return "befriended" if data.result == &"befriended" else ""
	return ""


static func picture(parent: Control, image: Texture2D, at: Vector2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = image
	result.position = at
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


## `margins` names the entry of MARGINS when it is not the picture's own.
static func frame(parent: Control, id: String, rect: Rect2, margins := "") -> NinePatchRect:
	var sides: Array = MARGINS[margins if not margins.is_empty() else id]
	var result := NinePatchRect.new()
	result.texture = texture(id)
	result.patch_margin_left = sides[0]
	result.patch_margin_top = sides[1]
	result.patch_margin_right = sides[2]
	result.patch_margin_bottom = sides[3]
	result.position = rect.position
	result.size = rect.size
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func button_style(id: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture(id)
	style.texture_margin_left = MARGINS["button"][0]
	style.texture_margin_top = MARGINS["button"][1]
	style.texture_margin_right = MARGINS["button"][2]
	style.texture_margin_bottom = MARGINS["button"][3]
	return style


## One line of text or, with a `size`, as many as fit into it.
static func text(parent: Control, words: String, at: Vector2, color: Color, size := Vector2.ZERO) -> Label:
	var label := Label.new()
	_letter(label, color)
	label.text = words
	label.position = at
	if size != Vector2.ZERO:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.clip_text = true
	parent.add_child(label)
	if size != Vector2.ZERO:
		# Before this the label has not measured its words with these letters.
		label.size = size
	return label


## A line that names keys, see PromptLabel.
static func prompt(parent: Control, color: Color) -> PromptLabel:
	var label := PromptLabel.new()
	_letter(label, color)
	parent.add_child(label)
	return label


static func _letter(label: Label, color: Color) -> void:
	label.add_theme_font_override("font", font())
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func text_right(parent: Control, words: String, right: Vector2, color: Color) -> Label:
	return text(parent, words, right - Vector2(text_width(words), 0), color)


static func text_width(words: String) -> float:
	return ceilf(font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x)


## The letters of src/ui/theme/game_theme.tres.
static func font() -> Font:
	return ThemeDB.get_project_theme().default_font
