extends SceneTree
## The water and mill set: sizes, tiles that join, and states that differ.

const GEN := "res://assets/gen/%s.png"
const WATER := [Color("#2f6880"), Color("#5f9fb0"), Color("#cfe6dc")]
const SIZES := {
	"pool_full": Vector2i(96, 96), "pool_low": Vector2i(96, 96), "pool_dry": Vector2i(96, 96),
	"pool_scum": Vector2i(32, 32), "reeds_green": Vector2i(32, 32), "reeds_choked": Vector2i(32, 32), "reeds_dry": Vector2i(32, 32),
	"snag_log": Vector2i(48, 32), "snag_stump": Vector2i(48, 32), "snag_brush": Vector2i(48, 32),
	"sluice_town": Vector2i(48, 40), "sluice_pool": Vector2i(48, 40),
	"mill_turning_0": Vector2i(40, 48), "mill_turning_1": Vector2i(40, 48),
	"mill_turning_2": Vector2i(40, 48), "mill_standing": Vector2i(40, 48),
	"garden_cabbage_green": Vector2i(32, 32), "garden_cabbage_brown": Vector2i(32, 32),
	"garden_beans_green": Vector2i(32, 32), "garden_beans_brown": Vector2i(32, 32),
	"garden_squash_green": Vector2i(32, 32), "garden_squash_brown": Vector2i(32, 32),
	"window_shuttered": Vector2i(15, 16),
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
	_expect(_water_pixels("pool_full") > 2000, "the full pool holds water")
	_expect(_water_pixels("pool_low") == 0, "the low pool is murky")
	_expect(_water_pixels("pool_dry") == 0, "the dry pool holds none")


func _check_mill() -> void:
	for pair: Array in [[0, 1], [1, 2], [2, 0]]:
		var first := images["mill_turning_%d" % pair[0]]
		var second := images["mill_turning_%d" % pair[1]]
		_expect(first.get_data() != second.get_data(), "wheel frames %s differ" % [pair])
		# Only the window, the wheel and the water may move; the house stands still.
		var house := Rect2i(0, 0, 16, 48)
		_expect(
			first.get_region(house).get_data() == second.get_region(house).get_data(), "the mill house stands still"
		)
	_expect(_water_pixels("mill_turning_0") > 50, "water drives the wheel")
	_expect(_water_pixels("mill_standing") == 0, "no water reaches the standing mill")


func _check_sluice() -> void:
	var left := Rect2i(6, 15, 15, 24)
	var right := Rect2i(26, 15, 15, 24)
	_expect(_water_pixels("sluice_town", left) > 100, "town: water in the left arch")
	_expect(_water_pixels("sluice_town", right) == 0, "town: right arch shut")
	_expect(_water_pixels("sluice_pool", right) > 100, "pool: water in the right arch")
	_expect(_water_pixels("sluice_pool", left) == 0, "pool: left arch shut")


func _check_window() -> void:
	var lamplight := Color("#edbd60")
	var house: Image = (load(GEN % "town_house") as Texture2D).get_image()
	house.convert(Image.FORMAT_RGBA8)
	var shutters := images["window_shuttered"].duplicate() as Image
	shutters.convert(Image.FORMAT_RGBA8)
	for origin: Vector2i in [Vector2i(10, 29), Vector2i(47, 29)]:
		house.blend_rect(shutters, Rect2i(Vector2i.ZERO, shutters.get_size()), origin)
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
