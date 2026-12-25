extends RefCounted
## Puts another picture in the place of one that the game has loaded. The texture itself stays
## and gets new pixels, and if need be another size. So everybody who holds it has the new picture at
## once: nodes, animations, themes, and constants in scripts, which nobody could change.

## What the game has made out of pictures and keeps: script -> variable. The entry "" is
## what it was made from.
const MADE: Dictionary[String, Array] = {
	"res://src/battle/moved_picture.gd": ["_made"],
	"res://src/battle/battle_backdrop.gd": ["_painted"],
	"res://src/game/familiar.gd": ["_frames", "_portraits"],
}

var link: Node
## Every changed picture. Somebody has to hold them: one that nobody uses yet would be forgotten, and the
## old one be read from the build when it is needed.
var _held: Dictionary[String, Texture2D] = {}


func _init(the_link: Node) -> void:
	link = the_link


func show_picture(path: String, png: PackedByteArray) -> Dictionary:
	# The engine would report an error for anything else.
	if png.slice(1, 4).get_string_from_ascii() != "PNG":
		return link.no("That is no PNG.")
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK or image.is_empty():
		return link.no("The PNG cannot be read.")
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture == null:
		_held[path] = ImageTexture.create_from_image(image)
		_held[path].take_over_path(path)
		return link.yes({"was": null, "size": [size.x, size.y]})
	var was := Vector2i(texture.get_size())
	if texture is ImageTexture:
		texture.set_image(image)
	elif not texture is CompressedTexture2D or not _load_into(texture, image):
		return link.no("%s is a %s, and its picture cannot be changed." % [path, texture.get_class()])
	_held[path] = texture
	_after(texture, was)
	return link.yes({"was": [was.x, was.y], "size": [size.x, size.y]})


## The engine reads a picture into a texture that is there only from a file of its own kind. This
## writes one, with plain pixels in it.
func _load_into(texture: CompressedTexture2D, image: Image) -> bool:
	var place: String = link.WORK + "picture.ctex"
	var file := FileAccess.open(place, FileAccess.WRITE)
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
	file.close()
	var is_loaded := texture.load(place) == OK
	DirAccess.remove_absolute(place)
	return is_loaded


## What was worked out from the old picture is worked out anew.
func _after(texture: Texture2D, was: Vector2i) -> void:
	forget_made()
	var size := Vector2(texture.get_size())
	for node: Node in link.scripts.all_nodes():
		if node is VisibleCreature:
			node._measured = null
		elif node is SeeThrough:
			node._images.erase(texture)
		elif node is Sprite2D and node.texture == texture and node.offset == Vector2(-was.x / 2.0, -was.y):
			# It stands on its feet, see WorldArt.stand().
			node.offset = Vector2(-size.x / 2.0, -size.y)
	redraw()


func forget_made() -> void:
	for path in MADE:
		for variable: String in MADE[path]:
			var made: Dictionary = (load(path) as Script).get(variable)
			for key: Variant in made.keys():
				if not (key is String and key == ""):
					made.erase(key)


## The game draws only what has changed, and knows nothing of this.
func redraw() -> void:
	for node: Node in link.scripts.all_nodes():
		if node is CanvasItem and node.is_visible_in_tree():
			node.queue_redraw()
