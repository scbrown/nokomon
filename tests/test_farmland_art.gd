extends SceneTree
## The farms west of Brassleaf: palette and sizes, pieces that join, ground that meets
## every other ground with a soft edge, sails that turn on a tower that does not, and
## a sample of 40 x 25 tiles where both states of the later choice show and count.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const GEN := "res://assets/gen/%s.png"
const FOLDER := "res://assets/gen/farm/"
const INK := Color("#172422")
## Beside earthy.pxl: the greens of the meadow, and the water of the pool.
const OWN_COLORS: Array[String] = ["8a9a4e", "74843c", "a9b45f", "5c6b34", "22494f", "183438", "5f9fb0"]
const SHADOW := "17242259"
const MEADOW := Color("#8a9a4e")
const NEARLY_EQUAL := 24.0 / 255.0
const TILE := 32
const PERSON := 24
const CREATURES: Array[String] = ["mossling", "cindervole", "gloamoth", "brackenewt", "mossbarrow", "kilnvole", "mirewarden"]
## Pieces that join themselves from left to right.
const ACROSS: Array[String] = ["hedge", "wall", "embankment", "embankment_stony", "embankment_worn", "embankment_underpass"]
const DOWN: Array[String] = ["hedge_down", "wall_down"]
## Door leaf: a place on it, clear of panels.
const DOORS := {"house": Vector2i(59, 60), "windmill_0": Vector2i(55, 126)}
## Of the arch, from the left and the top of the picture.
const ARCH := Rect2i(18, 43, 60, 45)

var failures := 0
var _palette := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var swatches := _image("earthy_swatches")
	for x in swatches.get_width():
		_palette[swatches.get_pixel(x, 0).to_html(false)] = true
	_check_colors()
	_check_joining()
	_check_ground()
	_check_buildings()
	_check_windmill()
	_check_embankment()
	_check_outlines()
	await _check_sample()
	if failures == 0:
		print("Farmland art tests passed.")
	quit(1 if failures else 0)


func _check_colors() -> void:
	for own in OWN_COLORS.slice(0, 4):
		for known: String in _palette:
			var a := Color(own)
			var b := Color(known)
			_expect(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() >= NEARLY_EQUAL, "#%s is not nearly #%s" % [own, known])
	var pictures := 0
	for file in ResourceLoader.list_directory(FOLDER):
		if not file.ends_with(".png"):
			continue
		pictures += 1
		var strange := {}
		var image := _image("farm/" + file.get_basename())
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				if color.a == 0.0 or _palette.has(color.to_html()) or color.to_html() == SHADOW:
					continue
				var name_of := color.to_html(false)
				if color.a < 1.0 or not (_palette.has(name_of) or name_of in OWN_COLORS):
					strange[color.to_html()] = true
		_expect(strange.is_empty(), "%s has only the colors of the world, not %s" % [file, strange.keys()])
	_expect(pictures >= 40, "the set is exported: %d pictures" % pictures)
	for creature in CREATURES:
		var image := _image(creature + "_idle_0")
		var same := 0
		for y in image.get_height():
			for x in image.get_width():
				same += int(image.get_pixel(x, y).is_equal_approx(MEADOW))
		_expect(same == 0, "%s has no holes on the meadow" % creature)


func _check_joining() -> void:
	for asset in ACROSS:
		var image := _image("farm/" + asset)
		var gaps := 0
		for y in image.get_height():
			gaps += int(_is_solid(image, 0, y) != _is_solid(image, image.get_width() - 1, y))
		_expect(gaps <= 2, "%s joins itself, but for blades of grass: %d gaps" % [asset, gaps])
	for asset in DOWN:
		var image := _image("farm/" + asset)
		var gaps := 0
		for x in image.get_width():
			gaps += int(_is_solid(image, x, 0) != _is_solid(image, x, image.get_height() - 1))
		_expect(gaps <= 3, "%s joins itself: %d gaps" % [asset, gaps])
	# Every ditch leaves its tile at the same place, on just the sides it is named for.
	var ditches := _image("farm/ditches")
	var ends := {"n": Vector2i(16, 0), "e": Vector2i(31, 16), "s": Vector2i(16, 31), "w": Vector2i(0, 16)}
	_expect(ditches.get_size() == Vector2i(TILE * FarmScenery.DITCHES.size(), TILE), "a tile for every piece of ditch")
	for index in FarmScenery.DITCHES.size():
		for side: String in ends:
			var place: Vector2i = ends[side] + Vector2i(index * TILE, 0)
			_expect((ditches.get_pixelv(place).a > 0.0) == (side in FarmScenery.DITCHES[index]), "ditch %s at %s" % [FarmScenery.DITCHES[index], side])


func _check_ground() -> void:
	var sheet := _image("farm/ground")
	_expect(sheet.get_size() == Vector2i(16, FarmGround.ROWS.length()) * TILE, "sixteen tiles for each ground")
	_expect((FarmGround.FIELDS.get_source(0) as TileSetAtlasSource).get_tiles_count() == 64, "all of them are in the tile set")
	for row in FarmGround.ROWS.length():
		var kind := FarmGround.ROWS[row]
		# What a side looks like, by the corners at its two ends.
		var sides := {}
		for mask in 16:
			var tile := sheet.get_region(Rect2i(mask * TILE, row * TILE, TILE, TILE))
			var covers := 15 if mask == 0 else mask
			for corner in 4:
				var at := Vector2i(corner % 2, corner / 2) * (TILE - 1)
				_expect((tile.get_pixelv(at).a == 1.0) == bool(covers & 1 << corner), "%s %d: corner %d" % [kind, mask, corner])
			if covers == 15:
				_expect(not _has_clear(tile), "%s %d has no holes" % [kind, mask])
			for side: Array in [["|", 0, 2, Vector2i.ZERO], ["|", 1, 3, Vector2i(TILE - 1, 0)], ["-", 0, 1, Vector2i.ZERO], ["-", 2, 3, Vector2i(0, TILE - 1)]]:
				var pair := "%s%d%d" % [side[0], covers >> side[1] & 1, covers >> side[2] & 1]
				var step := Vector2i.DOWN if side[0] == "|" else Vector2i.RIGHT
				var line := 0
				for index in TILE:
					line += int(tile.get_pixelv(side[3] + step * index).a == 1.0)
				if not sides.has(pair):
					sides[pair] = line
				_expect(absi(sides[pair] - line) <= 3, "%s %d joins its neighbors along %s: %d, not %d" % [kind, mask, pair, line, sides[pair]])
	# Whatever meets at a tile, something is there to draw.
	var known := WorldScenery.tiles_by_corners()
	for letters: String in ["MEPE", "MFFM", "SMPP", "BTMP", "TTPP", "BBBE", "MMMF", "PSSP"]:
		var here := letters
		for letter: String in FarmGround._fields_in(letters):
			here = FarmGround.uncovered(here, letter)
		_expect(known.has(here) or here[0] in FarmGround.ROWS, "%s lies on %s, which has a tile" % [letters, here])


func _check_buildings() -> void:
	for asset: String in DOORS:
		var image := _image("farm/" + asset)
		var place: Vector2i = DOORS[asset]
		var leaf := image.get_pixelv(place)
		var height := 1
		while image.get_pixelv(place + Vector2i(0, height)) == leaf:
			height += 1
		while image.get_pixelv(place - Vector2i(0, 1)) == leaf:
			place.y -= 1
			height += 1
		_expect(height >= PERSON / 2, "a door leaf of %s: %d" % [asset, height])
	_expect(_image("farm/house").get_width() > _image("scenery_house_red_lit").get_width(), "a farmhouse is longer than a town house")
	_expect(_image("farm/barn").get_width() == 128, "the barn has its size")


func _check_windmill() -> void:
	var first := _image("farm/windmill_0")
	var tower := Rect2i(0, 118, first.get_width(), first.get_height() - 118)
	var seen := {}
	for index in FarmScenery.WINDMILL_FRAMES:
		var image := _image("farm/windmill_%d" % index)
		_expect(image.get_size() == first.get_size(), "sails %d have the size of the others" % index)
		_expect(image.get_region(tower).get_data() == first.get_region(tower).get_data(), "the tower stands still in %d" % index)
		_expect(image.get_pixel(60, 57) == first.get_pixel(60, 57), "the hub stays in its place in %d" % index)
		seen[image.get_data()] = true
	_expect(seen.size() == FarmScenery.WINDMILL_FRAMES, "every picture of the sails is another one")
	_expect(FarmScenery.windmill_frames().get_frame_count(&"default") == FarmScenery.WINDMILL_FRAMES, "all of them play")


func _check_embankment() -> void:
	var closed := _image("farm/embankment")
	var open := _image("farm/embankment_underpass")
	_expect(open.get_size() == Vector2i(3 * closed.get_width(), closed.get_height()), "an underpass takes the place of three pieces")
	for y in closed.get_height():
		_expect(absi(int(_is_solid(closed, 31, y)) - int(_is_solid(open, 0, y))) == 0 or y < 4 or y > 78, "the slope goes on beside the underpass in row %d" % y)
	var middle := ARCH.get_center().x
	_expect(open.get_pixel(middle, ARCH.position.y + 2).a == 0.0 and open.get_pixel(middle, 87).a == 0.0, "the arch is open")
	_expect(open.get_pixel(middle, ARCH.position.y - 2).a == 1.0, "and closed above")
	var width := 0
	for x in open.get_width():
		width += int(open.get_pixel(x, 76).a == 0.0)
	_expect(width >= 48 and 88 - ARCH.position.y >= 44, "a grown creature fits through: %d" % width)
	_expect(_image("farm/underpass_floor").get_size() >= ARCH.size, "ground lies below all of the arch")


## What grows has ink around it, as everywhere.
func _check_outlines() -> void:
	for asset: String in ["hedge_bush", "tree_apple", "tree_plum"]:
		var image := _image("farm/" + asset)
		var edge := 0
		var inked := 0
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a == 1.0 and _is_edge(image, x, y):
					edge += 1
					inked += int(image.get_pixel(x, y).is_equal_approx(INK))
		_expect(inked >= 0.88 * edge, "%s: %d of %d edge pixels are ink" % [asset, inked, edge])


func _check_sample() -> void:
	var sample: FarmSample = load("res://tests/farmland/farm_sample.tscn").instantiate()
	root.add_child(sample)
	await process_frame
	var size := FarmSample.place().size() / FarmGround.TILE
	_expect(size == FarmSample.TILES and size.x >= 40 and size.y >= 25, "the sample has 40 x 25 tiles")
	for row in FarmSample.GROUND:
		_expect(row.length() == size.x + 1, "every row of corners is as long: %s" % row)
	_expect((sample.player.get_node("Sprite") as Node2D).scale == Vector2.ONE * ExplorationWorld.PIXEL, "the player has the world's pixels")
	_expect(sample.creatures.size() == 3, "three creatures")
	for creature in sample.creatures:
		_expect(creature.texture_rect().size == creature.creature_texture.get_size() * ExplorationWorld.PIXEL, "%s has its real size" % creature.creature_name)

	var meets := {}
	for sown: bool in [true, false]:
		for underpass: bool in [true, false]:
			sample.show_state(sown, underpass)
			var label := "sown %s, underpass %s" % [sown, underpass]
			for y in size.y:
				for x in size.x:
					var cell := Vector2i(x, y)
					var drawn := sample.scenery.ground.get_children().any(func(layer: TileMapLayer) -> bool: return layer.get_cell_source_id(cell) >= 0)
					_expect(drawn, "%s: there is ground at %s" % [label, cell])
			for child in sample.scenery.get_children():
				if child is Sprite2D or child is AnimatedSprite2D:
					_expect(child.scale == Vector2.ONE * ExplorationWorld.PIXEL and child.position == child.position.snappedf(ExplorationWorld.PIXEL), "%s: %s stands on whole pixels" % [label, child.position])
			for creature in sample.creatures:
				_expect(not sample.scenery.blocks(creature.feet()), "%s: %s has room" % [label, creature.creature_name])
			_expect(not sample.scenery.blocks(FarmSample.PLAYER_START), label + ": the player has room")
			# The old path, from the north through the line and then through the field.
			_expect(_goes(sample, Vector2(1440, 1000), Vector2(1440, 1420)) == underpass, label + ": the line lets through only by an underpass")
			_expect(_goes(sample, Vector2(1440, 1500), Vector2(1440, 2300)) != sown, label + ": the field lets through only when it is left")
	for y in size.y:
		for x in size.x:
			var here := FarmSample.GROUND[y].substr(x, 2) + FarmSample.GROUND[y + 1].substr(x, 2)
			for pair: String in ["ME", "MF", "MP", "MS", "MT", "MB"]:
				if pair[0] in here and pair[1] in here:
					meets[pair] = true
	_expect(meets.size() == 6, "meadow meets earth, forest floor, path and every field: %s" % [meets.keys()])
	sample.free()


## Whether the player gets there straight on, as if the key were held.
func _goes(sample: FarmSample, from: Vector2, to: Vector2) -> bool:
	var place := from
	for step in ceili(from.distance_to(to) / 6.0):
		place = sample.player.limit_step(place, place.move_toward(to, 6.0))
	return place.distance_to(to) < 6.0


static func _is_solid(image: Image, x: int, y: int) -> bool:
	return image.get_pixel(x, y).a == 1.0


static func _has_clear(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a < 1.0:
				return true
	return false


## Beside the shadow of the thing counts as outside.
static func _is_edge(image: Image, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside := Vector2i(x, y) + step
		if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(beside) or image.get_pixelv(beside).a < 1.0:
			return true
	return false


func _image(asset: String) -> Image:
	var path := GEN % asset
	if not ResourceLoader.exists(path):
		_expect(false, "%s is exported" % asset)
		return Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	var image := (load(path) as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
