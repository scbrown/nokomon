extends SceneTree
## Show the battle effects in the running game at the size of a battle: four
## screen pixels to one source pixel.
##
## godot --path . --script tests/tools/capture_effects.gd -- effects.png battle.png
##
## effects.png  every effect, all four frames, over the existing creatures
## battle.png   a wild encounter with two effects at their strongest frame

const PIXEL := 4
const EFFECTS := "res://assets/gen/effects/%s.png"
const NAMES: Array[String] = [
	"affinity_fire", "affinity_water", "affinity_earth", "affinity_air", "affinity_plant", "affinity_ice",
	"affinity_ghost", "affinity_mystic", "affinity_poison", "affinity_bug", "affinity_beast", "affinity_electric",
	"affinity_fungus", "affinity_dragon", "heal", "guard", "stat_up", "stat_down",
	"status_scorched", "status_poisoned", "status_soaked", "status_rooted", "status_dazed", "status_drowsy",
	"faint", "befriended",
]
## Light and dark, warm and cool, one after the other.
const CREATURES: Array[String] = ["mossling", "cindervole", "gloamoth", "brackenewt"]
const FRAME := 32
const STEP := 34
const COLUMNS := 3
const GROUP := Vector2i(4 * STEP + 8, STEP + 2)

var main: Main


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	var args := OS.get_cmdline_user_args()
	var rows := ceili(float(NAMES.size()) / COLUMNS)
	_resize(Vector2i(GROUP.x * COLUMNS, GROUP.y * rows) * PIXEL)
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(main)
	await process_frame
	main.world.set_player_input_enabled(false)
	main.world.start_encounter(main.world.creature_named("Mossling"))
	await process_frame

	var page := _new_page()
	_ground(page, Rect2i(0, 0, GROUP.x * COLUMNS, GROUP.y * rows), Color("#376c55"))
	for i in NAMES.size():
		var corner := Vector2i(i % COLUMNS, i / COLUMNS) * GROUP
		_ground(page, Rect2i(corner, GROUP), Color("#376c55") if (i % COLUMNS + i / COLUMNS) % 2 == 0 else Color("#123f38"))
		for frame in 4:
			var at := corner + Vector2i(5 + frame * STEP, 2)
			_creature(page, CREATURES[(frame + i) % CREATURES.size()], at)
			_effect(page, NAMES[i], frame, at)
	var result := await _save(args[0])
	page.free()

	_resize(Vector2i(1280, 720))
	page = _new_page()
	var backdrop := _picture(page, load("res://assets/gen/battle/backdrop_forest.png"), Vector2i.ZERO)
	backdrop.scale = Vector2(0.5, 0.5)
	for side: Array in [["cindervole", "guard", 3, Vector2i(69, 82)], ["mossling", "affinity_fire", 2, Vector2i(215, 63)]]:
		var shadow := _picture(page, load("res://assets/gen/battle/creature_shadow.png"), side[3] + Vector2i(2, 25))
		shadow.modulate.a = 0.8
		_creature(page, side[0], side[3])
		_effect(page, side[1], side[2], side[3])
	result = maxi(result, await _save(args[1]))
	quit(result)


func _resize(size: Vector2i) -> void:
	root.size = size
	root.content_scale_size = size


func _new_page() -> Control:
	var page := Control.new()
	page.scale = Vector2.ONE * PIXEL
	page.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	main.battle.add_child(page)
	return page


func _ground(page: Control, area: Rect2i, color: Color) -> void:
	var ground := ColorRect.new()
	ground.color = color
	ground.position = area.position
	ground.size = area.size
	page.add_child(ground)


func _creature(page: Control, id: String, at: Vector2i) -> void:
	_picture(page, load("res://assets/gen/%s_idle_0.png" % id), at)


func _effect(page: Control, id: String, frame: int, at: Vector2i) -> void:
	var part := AtlasTexture.new()
	part.atlas = load(EFFECTS % id)
	part.region = Rect2(frame * FRAME, 0, FRAME, FRAME)
	_picture(page, part, at)


func _picture(page: Control, texture: Texture2D, at: Vector2i) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.position = at
	page.add_child(picture)
	return picture


func _save(path: String) -> Error:
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)
