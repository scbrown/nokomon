extends SceneTree
## The water and mill set: sizes, tiles that join, and states that differ.

const GEN := "res://assets/gen/%s.png"
const WATER := [Color("#2f6880"), Color("#5f9fb0"), Color("#cfe6dc")]
const SIZES := {
	"pool_full": Vector2i(96, 96), "pool_low": Vector2i(96, 96), "pool_dry": Vector2i(96, 96),
	"pool_scum": Vector2i(32, 32), "reeds_green": Vector2i(32, 32), "reeds_choked": Vector2i(32, 32), "reeds_dry": Vector2i(32, 32),
	"snag_log": Vector2i(32, 24), "snag_stump": Vector2i(32, 24), "snag_brush": Vector2i(32, 24),
	"sluice_town": Vector2i(48, 40), "sluice_pool": Vector2i(48, 40),
	"sluice_shut": Vector2i(48, 40), "newt_tracks": Vector2i(32, 24),
	"lamp_dark": Vector2i(16, 32), "lamp_lit": Vector2i(16, 32), "lamp_light": Vector2i(48, 32),
	"mill_turning_0": Vector2i(56, 72), "mill_turning_1": Vector2i(56, 72),
	"mill_turning_2": Vector2i(56, 72), "mill_standing": Vector2i(56, 72),
	"garden_cabbage_green": Vector2i(32, 32), "garden_cabbage_brown": Vector2i(32, 32),
	"garden_beans_green": Vector2i(32, 32), "garden_beans_brown": Vector2i(32, 32),
	"garden_squash_green": Vector2i(32, 32), "garden_squash_brown": Vector2i(32, 32),
	"window_shuttered": Vector2i(20, 22),
}

var failures := 0
var images: Dictionary[String, Image] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for asset: String in SIZES:
		var path := GEN % asset
		if not ResourceLoader.exists(path):
			_expect(false, "%s is exported" % asset)
			continue
		images[asset] = (load(path) as Texture2D).get_image()
		_expect(images[asset].get_size() == SIZES[asset], "%s has its size" % asset)
	if failures == 0:
		_check_pool()
		_check_mill()
		_check_sluice()
		_check_window()
	if failures == 0:
		print("Water sprite tests passed.")
	quit(failures)


func _check_pool() -> void:
	for asset: String in ["pool_full", "pool_low", "pool_dry"]:
		var pool := images[asset]
		for i in 96:
			_expect(
				_opaque(pool, i, 0) == false and _opaque(pool, 0, i) == false, "%s leaves a margin" % asset
			)
			for j in 96:
				if _opaque(pool, i, j) != _opaque(images["pool_full"], i, j):
					_expect(false, "%s keeps the shared basin outline" % asset)
					return
		# The middle column and row repeat, so the shore must be level where they meet.
		for x: int in [31, 63, 64]:
			_expect(_shore(pool, x, true) == _shore(pool, 32, true), "%s top and bottom join" % asset)
		for y: int in [31, 63, 64]:
			_expect(_shore(pool, y, false) == _shore(pool, 32, false), "%s sides join" % asset)
	# Every crack that leaves a tile goes on in the next one, one pixel off at most.
	for column: bool in [true, false]:
		for joined: Array in [[31, 32], [63, 64], [63, 32]]:
			var here := _cracks(joined[0], column)
			var there := _cracks(joined[1], column)
			_expect(not here.is_empty(), "cracks cross the tile edge at %d" % joined[0])
			_expect(_all_near(here, there) and _all_near(there, here), "cracks join from %s" % [joined])
	_expect(_water_pixels("pool_full") > 2000, "the full pool holds water")
	_expect(_water_pixels("pool_low") == 0, "the low pool is murky")
	_expect(_water_pixels("pool_dry") == 0, "the dry pool holds none")


func _check_mill() -> void:
	for pair: Array in [[0, 1], [1, 2], [2, 0]]:
		var first := images["mill_turning_%d" % pair[0]]
		var second := images["mill_turning_%d" % pair[1]]
		_expect(first.get_data() != second.get_data(), "wheel frames %s differ" % [pair])
		# Only the window, the wheel and the water may move; the house stands still.
		var house := Rect2i(0, 0, 21, 72)
		_expect(
			first.get_region(house).get_data() == second.get_region(house).get_data(), "the mill house stands still"
		)
	var door := 0
	for y in 72:
		door += int(images["mill_standing"].get_pixel(14, y).is_equal_approx(Color("#4d3025")) and y > 40)
	_expect(door >= 22, "people fit through the mill door")
	_expect(_water_pixels("mill_turning_0") > 50, "water drives the wheel")
	_expect(_water_pixels("mill_standing") == 0, "no water reaches the standing mill")


func _check_sluice() -> void:
	var left := Rect2i(6, 15, 15, 24)
	var right := Rect2i(26, 15, 15, 24)
	_expect(_water_pixels("sluice_town", left) > 100, "town: water in the left arch")
	_expect(_water_pixels("sluice_town", right) == 0, "town: right arch shut")
	_expect(_water_pixels("sluice_pool", right) > 100, "pool: water in the right arch")
	_expect(_water_pixels("sluice_pool", left) == 0, "pool: left arch shut")
	_expect(_water_pixels("sluice_shut", left) + _water_pixels("sluice_shut", right) == 0, "undecided: both arches shut")


func _check_window() -> void:
	var lamplight := Color("#edbd60")
	var house: Image = (load(GEN % "town_house") as Texture2D).get_image()
	house.convert(Image.FORMAT_RGBA8)
	var shutters := images["window_shuttered"].duplicate() as Image
	shutters.convert(Image.FORMAT_RGBA8)
	# In world units: the present cottage has 4 to a pixel, the shutters 3.
	house.resize(house.get_width() * 4, house.get_height() * 4, Image.INTERPOLATE_NEAREST)
	shutters.resize(shutters.get_width() * 3, shutters.get_height() * 3, Image.INTERPOLATE_NEAREST)
	for origin: Vector2i in [Vector2i(10, 29), Vector2i(47, 29)]:
		house.blend_rect(shutters, Rect2i(Vector2i.ZERO, shutters.get_size()), origin * 4)
	_expect(_count(house, [lamplight], Rect2i(Vector2i.ZERO, house.get_size())) == 0, "shutters hide the lit panes")


func _opaque(image: Image, x: int, y: int) -> bool:
	return image.get_pixel(x, y).a > 0.0


## First and last painted pixel along one column or row.
func _shore(image: Image, at: int, column: bool) -> Vector2i:
	var result := Vector2i(-1, -1)
	for i in 96:
		if _opaque(image, at if column else i, i if column else at):
			if result.x < 0:
				result.x = i
			result.y = i
	return result


## Where cracks touch one column or row of the dry pool, inside the basin.
func _cracks(at: int, column: bool) -> Array[int]:
	var result: Array[int] = []
	for i in range(14, 88):
		var pixel := images["pool_dry"].get_pixel(at if column else i, i if column else at)
		if pixel.is_equal_approx(Color("#3d281f")):
			result.append(i)
	return result


func _all_near(some: Array[int], others: Array[int]) -> bool:
	return some.all(func(a: int) -> bool: return others.any(func(b: int) -> bool: return absi(a - b) <= 1))


func _water_pixels(asset: String, area := Rect2i()) -> int:
	var image := images[asset]
	return _count(image, WATER, area if area.has_area() else Rect2i(Vector2i.ZERO, image.get_size()))


func _count(image: Image, colors: Array, area: Rect2i) -> int:
	var total := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var pixel := image.get_pixel(x, y)
			for color: Color in colors:
				if pixel.is_equal_approx(color):
					total += 1
	return total


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
