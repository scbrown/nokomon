extends SceneTree
## The guardian's four frames and the Hollow's tiles: sizes, poses, palette, and
## the dark and lit version of every tile.

const FRAMES := ["idle_0", "idle_1", "roused", "calmed"]
const FLOOR := ["ground", "litter"]
const OVERLAYS := [
	"roots", "roots_end", "mushrooms",
	"trunk_top_left", "trunk_top_right",
	"trunk_middle_left", "trunk_middle_right",
	"trunk_foot_left", "trunk_foot_right",
]
const TILE_SETS := {
	"dark": "res://assets/gen/godot/hollow_dark_tileset.tres",
	"lit": "res://assets/world/hollow_lit_tileset.tres",
}
const SPIRAL := Color("#7f4b2d")
const TOOTH := Color("#f3e6bd")

var failures := 0
var _palette := {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var swatches := _image("res://assets/gen/earthy_swatches.png")
	for x in swatches.get_width():
		_palette[swatches.get_pixel(x, 0).to_html()] = true
	_check_guardian()
	_check_hollow()
	print("guardian art: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _check_guardian() -> void:
	var images := {}
	for frame: String in FRAMES:
		var image := _image("res://assets/gen/antlermoth_guardian_%s.png" % frame)
		if image.is_empty():
			return
		images[frame] = image
		_expect(image.get_size() == Vector2i(64, 64), "%s is 64x64" % frame)
		_expect(_only_palette(image), "%s uses the earthy palette" % frame)
		_expect(image.get_used_rect().end.y >= 63, "%s stands on the ground line" % frame)
		for other: String in images:
			if other != frame:
				_expect(images[other].get_data() != image.get_data(), "%s differs from %s" % [frame, other])
	var spirals: int = _count(images["idle_0"], SPIRAL)
	_expect(_count(images["calmed"], SPIRAL) * 2 <= spirals, "calmed eyes are half closed")
	_expect(_count(images["calmed"], SPIRAL) > 0, "calmed eyes are not shut")
	_expect(_count(images["roused"], SPIRAL) > spirals, "roused eyes are wide")
	_expect(_count(images["roused"], TOOTH) > _count(images["calmed"], TOOTH), "roused shows its teeth")


func _check_hollow() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gen/hollow_dark.json"))
	if not parsed is Dictionary:
		_expect(false, "hollow metadata")
		return
	var frames: Dictionary = parsed["frames"]
	_expect(frames.size() == FLOOR.size() + OVERLAYS.size(), "every tile")
	var atlases := {}
	for version: String in TILE_SETS:
		var tile_set: TileSet = load(TILE_SETS[version])
		var atlas := _image("res://assets/gen/hollow_%s.png" % version)
		if tile_set == null or atlas.is_empty():
			_expect(false, "%s tile set and atlas" % version)
			return
		_expect(tile_set.tile_size == Vector2i(32, 32), "%s tile set of 32 px tiles" % version)
		_expect(_only_palette(atlas), "the %s Hollow uses the earthy palette" % version)
		var source := tile_set.get_source(0) as TileSetAtlasSource
		_expect(source.texture.resource_path.ends_with("hollow_%s.png" % version), "%s texture" % version)
		_expect(source.get_tiles_count() == frames.size(), "%s tile set has every tile" % version)
		for tile: String in frames:
			_expect(source.has_tile(_region(frames[tile]).position / 32), "%s is in the tile set" % tile)
		atlases[version] = atlas
	_expect(atlases["dark"].get_size() == atlases["lit"].get_size(), "both atlases are one size")
	for tile: String in FLOOR + OVERLAYS:
		var frame = frames.get("hollow_" + tile)
		_expect(frame != null, "%s is drawn" % tile)
		if frame == null:
			continue
		var region := _region(frame)
		_expect(region.size == Vector2i(32, 32), "%s is 32x32" % tile)
		var dark: Image = atlases["dark"].get_region(region)
		var lit: Image = atlases["lit"].get_region(region)
		for image: Image in [dark, lit]:
			var holes := _count(image, Color.TRANSPARENT)
			_expect((holes == 0) == (tile in FLOOR), "%s covers its tile only if it is floor" % tile)
		_expect(_same_place(dark, lit), "%s has the same place in both atlases" % tile)
		_expect(_luminance(lit) > _luminance(dark) * 1.25, "%s is brighter when lit" % tile)


## Is everything drawn in the dark tile drawn in the lit one? The lit tile may add a glow.
func _same_place(dark: Image, lit: Image) -> bool:
	for y in dark.get_height():
		for x in dark.get_width():
			if dark.get_pixel(x, y).a > 0.0 and lit.get_pixel(x, y).a == 0.0:
				return false
	return true


func _region(frame: Dictionary) -> Rect2i:
	return Rect2i(int(frame["x"]), int(frame["y"]), int(frame["w"]), int(frame["h"]))


func _image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		_expect(false, "%s exists" % path)
		return Image.new()
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image


func _only_palette(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0 and not _palette.has(pixel.to_html()):
				return false
	return true


func _count(image: Image, color: Color) -> int:
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if (color.a == 0.0 and pixel.a == 0.0) or (color.a > 0.0 and pixel.is_equal_approx(color)):
				total += 1
	return total


## Mean brightness of the pixels that are drawn.
func _luminance(image: Image) -> float:
	var total := 0.0
	var drawn := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0:
				total += pixel.get_luminance()
				drawn += 1
	return total / maxi(drawn, 1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
