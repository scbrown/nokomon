extends PackChange
## Another picture. The texture stays, and gets new pixels and perhaps another size, so that
## whoever holds it has the new picture: nodes, animations, themes and constants.

const FOLDER := "res://assets/"
## The largest picture of the game has 640 x 360.
const LARGEST_SIDE := 2048
const MOST_PARTS := 10_000
const BROKEN := "The picture %s is broken."
const SIGNATURE: PackedByteArray = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]
## The engine reads a picture into a texture that is there only from a file of its own kind.
const PASSING := "user://pack_picture.ctex"

## Path -> the file that the game has in its place.
static var _own: Dictionary[String, String] = {}

var path := ""
## Of the picture, in pixels.
var size := Vector2i.ZERO
var _png: PackedByteArray
## Held as long as it is changed, or the engine would forget it and read the old one again.
var _texture: Texture2D
## Somebody has to hold a picture that the game does not have.
var _new: ImageTexture


func read(message: Dictionary, added: Dictionary[String, StringName]) -> String:
	if not is_path(message.get("path"), FOLDER, "png"):
		return "A picture has to be a .png in assets/."
	path = message.path
	key = path
	_png = Marshalls.base64_to_raw(message.png) if message.get("png") is String else PackedByteArray()
	size = size_of(_png)
	if size == Vector2i.ZERO:
		return BROKEN % path.get_file()
	if maxi(size.x, size.y) > LARGEST_SIDE:
		return "The picture %s is too large." % path.get_file()
	# Unpacked again when it is needed, because that takes far more memory.
	if decode(_png) == null:
		return BROKEN % path.get_file()
	if not ResourceLoader.exists(path):
		added[path] = &"Texture2D"
	elif not load(path) is CompressedTexture2D:
		return "%s cannot be another picture." % path.get_file()
	return ""


## Width and height of a whole PNG, or nothing if this is none. Found without unpacking it, so
## that a small file cannot ask for much memory, and one that was cut off is noticed.
static func size_of(png: PackedByteArray) -> Vector2i:
	if png.size() < 45 or png.slice(0, 8) != SIGNATURE:
		return Vector2i.ZERO
	var result := Vector2i.ZERO
	var place := 8
	for part in MOST_PARTS:
		if place + 12 > png.size():
			return Vector2i.ZERO
		var length := _number(png, place)
		var kind := png.slice(place + 4, place + 8).get_string_from_ascii()
		if part == 0:
			if kind != "IHDR" or length != 13:
				return Vector2i.ZERO
			result = Vector2i(_number(png, place + 8), _number(png, place + 12))
		place += 12 + length
		if kind == "IEND":
			return result if place == png.size() and result.x > 0 and result.y > 0 else Vector2i.ZERO
	return Vector2i.ZERO


## Four bytes, the largest first. Too large for a picture is as good as any other such number.
static func _number(bytes: PackedByteArray, place: int) -> int:
	return bytes[place] << 24 | bytes[place + 1] << 16 | bytes[place + 2] << 8 | bytes[place + 3] if bytes[place] < 0x40 else 0x3fffffff


## Null if it cannot be read. Ask size_of() first.
static func decode(png: PackedByteArray) -> Image:
	var result := Image.new()
	if result.load_png_from_buffer(png) != OK or result.is_empty():
		return null
	result.convert(Image.FORMAT_RGBA8)
	return result


func put() -> bool:
	var image := decode(_png)
	if not ResourceLoader.exists(path):
		_new = ImageTexture.create_from_image(image)
		_new.take_over_path(path)
		return true
	_texture = load(path)
	if _texture is ImageTexture:
		# An earlier pack has added it.
		_texture.set_image(image)
		return true
	var own: String = _texture.load_path
	if not _write(image) or _texture.load(PASSING) != OK:
		_texture.load(own if FileAccess.file_exists(own) else _own.get(path, own))
		return false
	DirAccess.remove_absolute(PASSING)
	if not _own.has(path):
		_own[path] = own
	return true


func take_back() -> void:
	if _new != null:
		_new.resource_path = ""
		_new = null
	elif _own.has(path):
		_texture.load(_own[path])
		_own.erase(path)
	_texture = null


## Plain pixels in the engine's own form.
func _write(image: Image) -> bool:
	var file := FileAccess.open(PASSING, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer("GST2".to_ascii_buffer())
	# The version, the size, no flags, no limit for smaller copies, and three empty places.
	for number: int in [1, image.get_width(), image.get_height(), 0, 0xffffffff, 0, 0, 0]:
		file.store_32(number)
	# Pixels as they are, the size once more, no smaller copies, and their format.
	file.store_32(0)
	file.store_16(image.get_width())
	file.store_16(image.get_height())
	file.store_32(0)
	file.store_32(image.get_format())
	file.store_buffer(image.get_data())
	return file.get_error() == OK
