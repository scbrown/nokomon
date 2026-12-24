extends SceneTree
## One hand drew it all: whoever lives in the world has the same dark outline
## without a gap, stands out from the forest floor and has a shadow of whole pixels.

## The outline color of everything that lives or grows.
const INK := Color("#172422")
const GEN := "res://assets/gen/%s.png"
const PEOPLE: Array[String] = ["corin", "doctor", "mill_keeper", "elder", "porter", "child"]
const CREATURES: Array[String] = [
	"mossling_idle", "cindervole_idle", "gloamoth_idle", "brackenewt_idle",
	"mossbarrow_idle", "kilnvole_idle", "mirewarden_idle", "antlermoth_guardian_idle",
]
## These meet the player on the floor of the forest.
const IN_THE_FOREST: Array[String] = ["mossling", "cindervole", "gloamoth", "brackenewt", "mossbarrow", "kilnvole", "mirewarden"]
const FOREST_FLOOR := Color("#396858")
## The least part of the edge that is ink. Lights, feelers and glowing cracks may
## touch it.
const INKED := 0.88

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_frames("player", load("res://assets/gen/player/player_frames.tres"))
	for id in PEOPLE:
		_check_frames(id, load("res://assets/people/%s_frames.tres" % id))
	for id in CREATURES:
		for frame in 2:
			var picture := _picture("%s_%d" % [id, frame])
			_check_outline(picture, "%s %d" % [id, frame])
			_expect(not _has_empty_row(picture), "%s %d has no gap across it" % [id, frame])
	for id in IN_THE_FOREST:
		for frame in 2:
			var name_and_frame := "%s_idle_%d" % [id, frame]
			_expect(_count(_picture(name_and_frame), FOREST_FLOOR) == 0, name_and_frame + " is nowhere the color of the forest floor")
	_expect(_count(_picture("green_neckerchief"), FOREST_FLOOR) == 0, "the neckerchief is no hole in its wearer")
	_check_outline(_picture("cold_locomotive"), "the locomotive")
	_expect(_count(_picture("sanctuary_tree"), FOREST_FLOOR) < 300, "the crown of the apple tree is not the color of the grass")
	_check_shadow()
	if failures == 0:
		print("Art style tests passed.")
	quit(failures)


func _check_frames(id: String, frames: SpriteFrames) -> void:
	for animation in frames.get_animation_names():
		for index in frames.get_frame_count(animation):
			_check_outline(frames.get_frame_texture(animation, index).get_image(), "%s %s %d" % [id, animation, index])


func _check_shadow() -> void:
	var rows := VisibleCreature.shadow_rows(Vector2(0, 21), Vector2i(9, 4))
	_expect(rows.size() == 8, "a shadow is eight pixels high")
	for row in rows:
		for number: float in [row.position.x, row.position.y, row.size.x, row.size.y]:
			_expect(fmod(number, ExplorationWorld.PIXEL) == 0.0, "a shadow has whole pixels, not %s" % row)
	_expect(rows[0].size.x < rows[3].size.x and rows[3].size.x == 18.0 * ExplorationWorld.PIXEL, "a shadow is round and as wide as asked")


func _check_outline(image: Image, label: String) -> void:
	var edge := 0
	var inked := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0 and _is_edge(image, x, y):
				edge += 1
				inked += int(image.get_pixel(x, y).is_equal_approx(INK))
	_expect(edge > 0 and inked >= INKED * edge, "%s: %d of %d edge pixels are ink" % [label, inked, edge])


static func _is_edge(image: Image, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside := Vector2i(x, y) + step
		if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(beside) or image.get_pixelv(beside).a == 0.0:
			return true
	return false


func _picture(asset: String) -> Image:
	return (load(GEN % asset) as Texture2D).get_image()


static func _count(image: Image, color: Color) -> int:
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			total += int(image.get_pixel(x, y).is_equal_approx(color))
	return total


static func _has_empty_row(image: Image) -> bool:
	var used := image.get_used_rect()
	for y in range(used.position.y, used.end.y):
		if image.get_region(Rect2i(0, y, image.get_width(), 1)).is_invisible():
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
