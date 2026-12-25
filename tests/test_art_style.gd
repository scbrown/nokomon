extends SceneTree
## One hand drew it all: whoever lives in the world has the same dark outline
## without a gap, stands out from the forest floor and has a shadow of whole pixels.
## Neckwear goes around its wearer, and no two things share a sign.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## The outline color of everything that lives or grows.
const INK := Color("#172422")
const GEN := "res://assets/gen/%s.png"
const PEOPLE: Array[String] = ["corin", "doctor", "mill_keeper", "ice_keeper", "elder", "porter", "child", "milliner", "gatherer"]
const CREATURES: Array[String] = [
	"mossling_idle", "cindervole_idle", "gloamoth_idle", "brackenewt_idle",
	"mossbarrow_idle", "kilnvole_idle", "mirewarden_idle", "antlermoth_guardian_idle",
	"sparchin_idle", "levinback_idle", "lambcap_idle", "ringram_idle", "galewit_idle", "frazel_idle", "drovewyrm_idle", "hodmadross_idle",
	"tarrier_idle",
]
## These meet the player on the floor of the forest.
const IN_THE_FOREST: Array[String] = [
	"mossling", "cindervole", "gloamoth", "brackenewt", "mossbarrow", "kilnvole", "mirewarden",
	"sparchin", "levinback", "lambcap", "ringram", "galewit", "frazel", "drovewyrm", "hodmadross", "tarrier",
]
const FOREST_FLOOR := Color("#396858")
const SHADOW_ON_BOARDS := Color("#38271f")
## The ink that battles had before.
const OLD_INK := Color("#202c27")
## These have no neck. A small cloth in the middle of them looks like an open mouth.
const ROUND: Array[StringName] = [&"cindervole", &"kilnvole", &"mossling", &"mossbarrow", &"mirewarden"]
## Colors closer than this look the same, so one of them is a mistake.
const NEARLY_EQUAL := 24.0 / 255.0
## The least part of the edge that is ink. Lights, feelers and glowing cracks may
## touch it.
const INKED := 0.88

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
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
	_check_neckwear()
	_check_signs()
	_check_colors()
	_check_aloe()
	await _check_shadows_in_world()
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


## Everybody has a shadow at their feet, and nobody has one where no light is.
func _check_shadows_in_world() -> void:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	await process_frame
	var world := main.world
	var companion: AnimatedSprite2D = get_first_node_in_group(&"familiar")
	var bodies: Array[Node] = [world.player.get_node("Sprite"), companion]
	for sprite: AnimatedSprite2D in world.find_children("*", "AnimatedSprite2D", true, false):
		# Whoever is not here yet, such as the gatherer before the Hollow is open, needs none.
		if sprite.sprite_frames.resource_path.begins_with("res://assets/people/") and sprite.is_visible_in_tree():
			bodies.append(sprite)
	_expect(bodies.size() >= 8, "player, familiar and six people")
	for body: AnimatedSprite2D in bodies:
		var shadow: Node2D = body.get_node_or_null("Shadow")
		var label := body.sprite_frames.resource_path.get_file()
		_expect(shadow != null and shadow.is_visible_in_tree() and shadow.show_behind_parent, label + " has a shadow behind it")
		_expect(body.scale == Vector2.ONE * ExplorationWorld.PIXEL, label + " has the world's pixels")
	for row in VisibleCreature.shadow_rows(Vector2(0, 2), WorldArt.SHADOW_RADII, 1):
		_expect(row == Rect2(Rect2i(row)) and row.size.y == 1.0, "a small shadow has whole source pixels, not %s" % row)

	world.place_player(Vector2(2300, 640))
	var near := WorldArt.person(world, "corin", Vector2(2360, 640))
	var far := WorldArt.person(world, "corin", Vector2(2800, 900))
	await process_frame
	await process_frame
	_expect(near.get_node("Shadow").self_modulate.a == 1.0, "a shadow in the light of the familiar")
	_expect(far.get_node("Shadow").self_modulate.a == 0.0, "no shadow in the dark of the Hollow")
	main.free()


## On a round creature every cloth ends at the edge of the body, in every frame.
func _check_neckwear() -> void:
	for id in ROUND:
		var idle := ContentCatalog.creature(id).battle_idle
		for accessory: String in AttachmentPoints.accessory_ids():
			if AttachmentPoints.accessory_point(accessory) != &"neck":
				continue
			var cloth := AttachmentPoints.accessory_texture(
				AttachmentPoints.accessory_picture(accessory, id, &"idle")
			).get_image()
			for frame in idle.get_frame_count(&"idle"):
				var body := idle.get_frame_texture(&"idle", frame).get_image()
				var corner: Vector2i = AttachmentPoints.accessory_position(id, &"idle", frame, accessory)
				for column: int in [0, cloth.get_width() - 1]:
					var ends_at_edge := false
					for y in cloth.get_height():
						if cloth.get_pixel(column, y).a > 0.0:
							ends_at_edge = ends_at_edge or _is_near_edge(body, corner + Vector2i(column, y))
					_expect(ends_at_edge, "%s %d: %s goes around the body" % [id, frame, accessory])


## Outline or nothing, here or one pixel to a side.
static func _is_near_edge(body: Image, place: Vector2i) -> bool:
	for x in range(place.x - 1, place.x + 2):
		if x < 0 or x >= body.get_width():
			return true
		var color := body.get_pixel(x, place.y)
		if color.a == 0.0 or color.is_equal_approx(INK):
			return true
	return false


func _check_signs() -> void:
	_expect(PartyScreen.BADGE != InventoryScreen.BADGE, "the party has a sign of its own")
	_expect(_parts(_picture("pocket_treats")) == 1, "treats are one biscuit, not the pads of a paw like Instinct")


## How many parts the outline divides a picture into.
static func _parts(image: Image) -> int:
	var open: Array[Vector2i] = []
	var seen := {}
	var parts := 0
	for y in image.get_height():
		for x in image.get_width():
			open.append(Vector2i(x, y))
			var is_new := false
			while not open.is_empty():
				var place: Vector2i = open.pop_back()
				if seen.has(place) or not Rect2i(Vector2i.ZERO, image.get_size()).has_point(place):
					continue
				var color := image.get_pixelv(place)
				if color.a == 0.0 or color.is_equal_approx(INK):
					continue
				seen[place] = true
				is_new = true
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					open.append(place + step)
			parts += int(is_new)
	return parts


## One ink everywhere, and no creature has a color that only nearly is one of the palette.
func _check_colors() -> void:
	_expect(BattleArt.INK == INK, "battles have the ink of the world")
	for folder: String in ["res://assets/gen/battle/", "res://assets/gen/effects/"]:
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".png"):
				_expect(_count((load(folder + file) as Texture2D).get_image(), OLD_INK) == 0, file + " has the one ink")
	var palette := _colors(_picture("earthy_swatches"))
	for id in CREATURES:
		for color: Color in _colors(_picture(id + "_0")):
			for known: Color in palette:
				var distance := Vector3(color.r - known.r, color.g - known.g, color.b - known.b).length()
				_expect(
					palette.has(color) or distance >= NEARLY_EQUAL,
					"%s: #%s is nearly #%s" % [id, color.to_html(false), known.to_html(false)]
				)


static func _colors(image: Image) -> Dictionary:
	var colors := {}
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				colors[image.get_pixel(x, y)] = true
	return colors


## Outlined like the fern beside it, and lit from the left.
func _check_aloe() -> void:
	var aloe := _picture("clinic_plant_aloe")
	_expect(_middle(aloe, Color("#bdd28c")) < _middle(aloe, Color("#285f52")), "the aloe is lit from the left")
	for y in aloe.get_height():
		for x in aloe.get_width():
			if aloe.get_pixel(x, y).is_equal_approx(SHADOW_ON_BOARDS):
				aloe.set_pixel(x, y, Color.TRANSPARENT)
	_check_outline(aloe, "the aloe")


## The mean column of a color.
static func _middle(image: Image, color: Color) -> float:
	var sum := 0.0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).is_equal_approx(color):
				sum += x
	return sum / _count(image, color)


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
