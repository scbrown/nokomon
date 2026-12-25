extends SceneTree
## Lay every part of the battle interface art out beside the existing sprites,
## with a copy in gray, at the size it is drawn for: a 640 x 360 view at 2x.
##
## godot --path . --script tests/tools/capture_battle_ui.gd -- /tmp/parts.png
##
## capture_battle.gd shows the parts in use.

const ART := "res://assets/gen/battle/"
const CREAM := Color("#f0e2bd")
const MINT := Color("#a4d6ad")
const AFFINITIES: Array[String] = [
	"fire", "water", "earth", "air", "plant", "ice", "ghost",
	"mystic", "poison", "bug", "beast", "electric", "fungus", "dragon",
]
const STATUSES: Array[String] = ["scorched", "poisoned", "soaked", "rooted", "dazed", "drowsy"]
const INTENTS: Array[String] = ["strike", "guard", "hinder", "recover", "switch"]
const COMMANDS: Array[String] = ["techniques", "instinct", "switch", "withdraw"]
## Nine-patch margins: left, top, right, bottom.
const MARGINS := {
	"button": [10, 10, 26, 28],
	"card_opponent": [10, 10, 26, 28],
	"card_player": [10, 10, 30, 36],
	"status_tag": [6, 6, 6, 6],
	"hp_trough": [4, 4, 4, 4],
	"hp_fill": [2, 2, 2, 2],
}

var font: Font


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	font = _pixel_font()
	var view := Control.new()
	view.size = Vector2(640, 360)
	view.scale = Vector2(2, 2)
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(view)
	_build_parts(view)
	quit(await _save(OS.get_cmdline_user_args()[0]))


func _save(path: String) -> Error:
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)


func _build_parts(view: Control) -> void:
	var page := ColorRect.new()
	page.color = Color("#376c55")
	page.size = view.size
	view.add_child(page)
	# Existing sprites at the same pixel size, for comparison.
	var x := 8.0
	for id: String in ["mossling", "cindervole", "gloamoth", "brackenewt"]:
		_picture(view, load("res://assets/gen/%s_idle_0.png" % id), Vector2(x, 6))
		x += 36
	_picture(view, load("res://assets/gen/scenery_fence.png"), Vector2(x, 12))
	_picture(view, load("res://assets/gen/scenery_clinic.png"), Vector2(x + 22, 2))
	for i in 3:
		var bar := Rect2(262, 8 + i * 14, 120, 10)
		_hp_bar(view, bar, [1.0, 0.45, 0.18][i])
	for id: String in ["medallion_opponent", "medallion_player", "intent_bubble", "focus_gem"]:
		_sprite(view, id, Vector2(396 + 34 * ["medallion_opponent", "medallion_player", "intent_bubble", "focus_gem"].find(id), 8))
	for i in STATUSES.size():
		_status(view, STATUSES[i], Vector2(262 + (i % 4) * 92, 48 + (i / 4) * 20))

	# Every icon on the light card, on the dark card and in gray.
	var icons: Array[String] = []
	for id in AFFINITIES:
		icons.append("affinity_" + id)
	for id in STATUSES:
		icons.append("status_" + id)
	for id in INTENTS:
		icons.append("intent_" + id)
	var gray := ShaderMaterial.new()
	gray.shader = Shader.new()
	gray.shader.code = (
		"shader_type canvas_item; void fragment() "
		+ "{ COLOR = vec4(vec3(dot(texture(TEXTURE, UV).rgb, vec3(0.299, 0.587, 0.114))),"
		+ " texture(TEXTURE, UV).a); }"
	)
	for row in 3:
		var strip := ColorRect.new()
		strip.color = [CREAM, Color("#123f38"), Color("#808080")][row]
		strip.position = Vector2(8, 92 + row * 22)
		strip.size = Vector2(24 * 26, 20)
		view.add_child(strip)
		for i in icons.size():
			var icon := _sprite(view, icons[i], Vector2(13 + i * 26, 94 + row * 22))
			if row == 2:
				icon.material = gray

	for row in 3:
		for i in COMMANDS.size():
			_command(view, COMMANDS[i], ["", "_focus", "_disabled"][row], Rect2(10 + i * 157, 166 + row * 65, 148, 52))


func _command(view: Control, id: String, state: String, rect: Rect2) -> void:
	_frame(view, "button_" + id + state, rect, "button")
	var emblem := _sprite(view, "command_" + id, rect.position + Vector2(12, 12))
	var color := CREAM
	if state == "_disabled":
		emblem.modulate = Color(1, 1, 1, 0.45)
		color = Color(MINT, 0.5)
	_text(view, id.to_upper(), rect.position + Vector2(42, 16), color)
	if state == "_focus":
		_sprite(view, "focus_gem", rect.position + Vector2(roundf(rect.size.x / 2) - 8, rect.size.y - 6))


func _status(view: Control, id: String, at: Vector2) -> void:
	var width := font.get_string_size(id.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 28
	_frame(view, "status_tag", Rect2(at, Vector2(ceilf(width), 18)))
	_sprite(view, "status_" + id, at + Vector2(3, 1))
	_text(view, id.to_upper(), at + Vector2(22, 1), MINT)


func _hp_bar(view: Control, rect: Rect2, share: float) -> void:
	_frame(view, "hp_trough", rect)
	var stage := "high" if share > 0.5 else ("half" if share > 0.25 else "low")
	var width := roundf((rect.size.x - 4) * share)
	_frame(view, "hp_fill_" + stage, Rect2(rect.position + Vector2(2, 2), Vector2(width, 6)), "hp_fill")


func _frame(view: Control, id: String, rect: Rect2, margins := "") -> void:
	var patch := NinePatchRect.new()
	patch.texture = load(ART + id + ".png")
	var sides: Array = MARGINS[margins if margins != "" else id]
	patch.patch_margin_left = sides[0]
	patch.patch_margin_top = sides[1]
	patch.patch_margin_right = sides[2]
	patch.patch_margin_bottom = sides[3]
	if margins == "hp_fill":
		patch.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	patch.position = rect.position
	patch.size = rect.size
	view.add_child(patch)


func _sprite(view: Control, id: String, at: Vector2) -> TextureRect:
	return _picture(view, load(ART + id + ".png"), at)


func _picture(view: Control, texture: Texture2D, at: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.position = at
	view.add_child(picture)
	return picture


func _text(view: Control, words: String, at: Vector2, color: Color, right_width := 0.0) -> void:
	var label := Label.new()
	label.text = words
	label.position = at
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", color)
	if right_width > 0.0:
		label.size.x = right_width
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	view.add_child(label)


## The built-in font without smoothing, so its pixels match the art.
func _pixel_font() -> Font:
	var plain := ThemeDB.fallback_font.duplicate() as FontFile
	plain.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	plain.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	plain.hinting = TextServer.HINTING_NORMAL
	plain.oversampling = 1.0
	return plain
