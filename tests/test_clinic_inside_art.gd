extends SceneTree
## The clinic from the inside: every piece is there, tiles join, people fit
## through the doors and all colors are those of the world.

const GEN := "res://assets/gen/%s.png"
const TILE := 32
const SIZES := {
	"clinic_tiles": Vector2i(256, 160), "clinic_window": Vector2i(64, 32), "clinic_door_back": Vector2i(32, 48),
	"clinic_herbs": Vector2i(32, 32), "clinic_bed": Vector2i(32, 48), "clinic_bed_open": Vector2i(32, 48),
	"clinic_nest": Vector2i(48, 32), "clinic_cabinet": Vector2i(32, 48), "clinic_stove_0": Vector2i(32, 56),
	"clinic_stove_1": Vector2i(32, 56), "clinic_desk": Vector2i(48, 40), "clinic_rug": Vector2i(64, 32),
	"clinic_plant_fern": Vector2i(32, 32), "clinic_plant_aloe": Vector2i(32, 32),
	"sanctuary_shelter": Vector2i(64, 64), "sanctuary_trough": Vector2i(32, 24),
	"sanctuary_straw": Vector2i(32, 24), "sanctuary_tree": Vector2i(64, 72),
}
## The water colors that world/water.pxl added; earthy.pxl has no blue.
const WATER: Array[String] = ["#1d4459", "#2f6880", "#5f9fb0", "#cfe6dc"]
## Tiles that fill their square: floor, and paddock ground.
const SOLID: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
]
## People are 24 pixels tall.
const PERSON := 24

var failures := 0
var images: Dictionary[String, Image] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for asset: String in SIZES:
		if not ResourceLoader.exists(GEN % asset):
			_expect(false, "%s is exported" % asset)
			continue
		images[asset] = (load(GEN % asset) as Texture2D).get_image()
		_expect(images[asset].get_size() == SIZES[asset], "%s has its size" % asset)
	if failures == 0:
		_check_colors()
		_check_tiles()
		_check_pieces()
	if failures == 0:
		print("Clinic inside art tests passed.")
	quit(failures)


func _check_colors() -> void:
	var allowed := {}
	for color in WATER:
		allowed[Color(color).to_html()] = true
	var swatches := (load(GEN % "earthy_swatches") as Texture2D).get_image()
	for x in swatches.get_width():
		allowed[swatches.get_pixel(x, 0).to_html()] = true
	for asset in images:
		var strays := 0
		var image := images[asset]
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				strays += int(color.a > 0.0 and not allowed.has(color.to_html()))
		_expect(strays == 0, "%s uses only world colors (%d stray pixels)" % [asset, strays])


func _check_tiles() -> void:
	for cell in SOLID:
		_expect(_opaque_in(_tile(cell), Rect2i(0, 0, TILE, TILE)) == TILE * TILE, "tile %s has no holes" % cell)
	# Boards run on: every floor tile has its seams in the same rows at both sides.
	for x in 5:
		var tile := _tile(Vector2i(x, 0))
		for y in range(7, TILE, 8):
			# Inside the patch of sunlight, between tiles 3 and 4, the seams are lighter.
			var left := "#bd8b57" if x == 4 and y < 31 else "#9a7448"
			var right := "#bd8b57" if x == 3 and y < 31 else "#9a7448"
			_expect(_is(tile, 0, y, left) and _is(tile, 31, y, right), "floor %d joins at row %d" % [x, y])
	for x in 4:
		var upper := _tile(Vector2i(x, 1))
		_expect(_opaque_in(upper, Rect2i(0, 0, TILE, 16)) == 0, "the paddock shows above wall %d" % x)
	# The wall top runs level along the back and round every corner.
	for x: int in [1, 2]:
		_expect(_opaque_in(_tile(Vector2i(x, 1)), Rect2i(0, 16, TILE, 16)) == TILE * 16, "back wall %d is closed" % x)
		_expect(_opaque_in(_tile(Vector2i(x, 2)), Rect2i(0, 0, TILE, TILE)) == TILE * TILE, "back wall %d reaches the floor" % x)
	for pair: Array in [[Vector2i(0, 1), 24], [Vector2i(3, 1), 0], [Vector2i(4, 2), 24], [Vector2i(5, 2), 0]]:
		_expect(_opaque_in(_tile(pair[0]), Rect2i(pair[1], 0, 8, TILE)) >= 64, "corner %s is closed" % pair[0])
	# Fence rails leave a tile where the next one takes them up.
	for y in TILE:
		var rail := _tile(Vector2i(0, 4)).get_pixel(31, y).a > 0.0
		for next: Vector2i in [Vector2i(0, 4), Vector2i(4, 4), Vector2i(6, 4)]:
			_expect((_tile(next).get_pixel(0, y).a > 0.0) == rail, "fence joins %s at row %d" % [next, y])


func _check_pieces() -> void:
	var door := images["clinic_door_back"]
	var height := 0
	for y in door.get_height():
		height += int(_is(door, 8, y, "#396858"))
	_expect(height >= PERSON, "people fit through the back door (%d)" % height)
	var gap := 0
	for x in TILE:
		gap += int(_is(_tile(Vector2i(7, 1)), x, 5, "#cbbd98"))
	_expect(gap >= PERSON, "people fit through the front door (%d)" % gap)
	var window := images["clinic_window"]
	_expect(_count(window, "#dce7bd") > 60 and _count(window, "#6f9d55") > 100, "the window shows sky and paddock")
	_expect(_count(images["sanctuary_trough"], "#2f6880") > 40, "the trough holds water")
	_expect(images["clinic_bed"].get_data() != images["clinic_bed_open"].get_data(), "a bed can look slept in")
	# Only the fire behind the grate moves.
	var changed := Rect2i()
	for y in SIZES["clinic_stove_0"].y:
		for x in TILE:
			if images["clinic_stove_0"].get_pixel(x, y) != images["clinic_stove_1"].get_pixel(x, y):
				var pixel := Rect2i(x, y, 1, 1)
				changed = changed.merge(pixel) if changed.has_area() else pixel
	_expect(changed.has_area() and Rect2i(10, 30, 13, 10).encloses(changed), "only the stove's fire moves (%s)" % changed)


func _tile(cell: Vector2i) -> Image:
	return images["clinic_tiles"].get_region(Rect2i(cell * TILE, Vector2i(TILE, TILE)))


func _is(image: Image, x: int, y: int, color: String) -> bool:
	return image.get_pixel(x, y).is_equal_approx(Color(color))


func _opaque_in(image: Image, area: Rect2i) -> int:
	var total := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			total += int(image.get_pixel(x, y).a > 0.0)
	return total


func _count(image: Image, color: String) -> int:
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			total += int(_is(image, x, y, color))
	return total


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
