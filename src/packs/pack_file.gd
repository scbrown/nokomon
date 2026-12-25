class_name PackFile
extends RefCounted
## A pack: changes to the game in one file, made by `pack` in the workshop, see
## docs/book/src/making/live.md. The file is JSON:
##
##     {"nokopack": 1, "id": "red-moss", "name": "Red Moss", "by": "", "about": "", "made_for": "1a2b3c4d",
##         "picture": PNG as BASE64, "changes": [the messages that the workshop sends to a game]}
##
## It comes from a stranger. Nothing of it is ever given to a loader of the engine that could
## make an object of it: only JSON, PNG and sounds are read, and all the rest are plain
## values. So there is no way in it for code. One change that is refused refuses the whole pack.

const ENDING := "nokopack"
const FORMAT := 1
## With all that is unpacked from it a phone still has room for the game.
const MOST_BYTES := 8 << 20
const MOST_PIXELS := 1 << 24
const MOST_CHANGES := 2000
const LONGEST_NAME := 24
const LONGEST_ABOUT := 120
const LONGEST_ID := 48
const LARGEST_PICTURE := 512
const KINDS: Dictionary[String, GDScript] = {
	"picture": preload("res://src/packs/picture_change.gd"),
	"animation": preload("res://src/packs/animation_change.gd"),
	"points": preload("res://src/packs/points_change.gd"),
	"set": preload("res://src/packs/value_change.gd"),
	"sound": preload("res://src/packs/sound_change.gd"),
}
const NO_PACK := "This file is no pack."
const TOO_LARGE := "This file is too large for a pack."
const HAS_CODE := "There is code in it, and a pack may hold none."

static var _id_form := RegEx.create_from_string("^[a-z0-9]+(-[a-z0-9]+)*$")

## Where it is, or "" for one that is not kept yet.
var path := ""
var id := ""
var name := ""
var by := ""
var about := ""
## The version of the game it was made for, for people to read.
var made_for := ""
var picture: Texture2D
var changes: Array[PackChange] = []
## Why it cannot be used, or "".
var problem := ""


static func open(from: String) -> PackFile:
	var file := FileAccess.open(from, FileAccess.READ)
	var pack: PackFile
	if file == null:
		pack = PackFile.new()
		pack.problem = NO_PACK
	elif file.get_length() > MOST_BYTES:
		pack = PackFile.new()
		pack.problem = TOO_LARGE
	else:
		pack = read(file.get_buffer(file.get_length()))
	pack.path = from
	if pack.name.is_empty():
		pack.name = _line(from.get_file().get_basename(), LONGEST_NAME)
	return pack


## Look at everything in it. The game stays as it is.
static func read(bytes: PackedByteArray) -> PackFile:
	var pack := PackFile.new()
	pack.problem = TOO_LARGE if bytes.size() > MOST_BYTES else pack._read(bytes)
	if not pack.problem.is_empty():
		pack.changes.clear()
	return pack


func _read(bytes: PackedByteArray) -> String:
	# The engine would report an error for anything that is no text.
	if bytes.is_empty() or bytes[0] != 0x7b or bytes.has(0):
		return NO_PACK
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return NO_PACK
	var data: Dictionary = json.data
	if not PackChange.is_whole(data.get("nokopack"), 1, 1 << 30):
		return NO_PACK
	if data.nokopack > FORMAT:
		return "It is for a newer version of the game."
	if not data.get("id") is String or data.id.length() > LONGEST_ID or _id_form.search(data.id) == null:
		return NO_PACK
	id = data.id
	name = _line(data.get("name"), LONGEST_NAME)
	by = _line(data.get("by"), LONGEST_NAME)
	about = _line(data.get("about"), LONGEST_ABOUT)
	made_for = _line(data.get("made_for"), LONGEST_NAME)
	if name.is_empty():
		name = id
	if not data.get("changes") is Array or data.changes.is_empty():
		return "It changes nothing."
	if data.changes.size() > MOST_CHANGES:
		return TOO_LARGE
	var why := _read_picture(data.get("picture"))
	return why if not why.is_empty() else _read_changes(data.changes)


func _read_picture(value: Variant) -> String:
	if value == null:
		return ""
	var png := Marshalls.base64_to_raw(value) if value is String else PackedByteArray()
	var size: Vector2i = KINDS.picture.size_of(png)
	if size == Vector2i.ZERO:
		return "Its own picture is broken."
	if maxi(size.x, size.y) > LARGEST_PICTURE:
		return "Its own picture is too large."
	var image: Image = KINDS.picture.decode(png)
	if image == null:
		return "Its own picture is broken."
	picture = ImageTexture.create_from_image(image)
	return ""


func _read_changes(messages: Array) -> String:
	var added: Dictionary[String, StringName] = {}
	var keys := {}
	var pixels := 0
	for message: Variant in messages:
		if not message is Dictionary or not message.get("do") is String:
			return NO_PACK
		if message.do == "code":
			return HAS_CODE
		if not KINDS.has(message.do):
			return "It wants something that a pack cannot do: %s." % _line(message.do, LONGEST_NAME)
		var change: PackChange = KINDS[message.do].new()
		var why := change.read(message, added)
		if not why.is_empty():
			return why
		if keys.has(change.key):
			return "It changes the same thing twice."
		keys[change.key] = true
		changes.append(change)
		if message.do == "picture":
			pixels += change.size.x * change.size.y
			if pixels > MOST_PIXELS:
				return TOO_LARGE
	return ""


## Words of a stranger for one line of the screen.
static func _line(value: Variant, longest: int) -> String:
	if not value is String:
		return ""
	return value.strip_escapes().strip_edges().left(longest)
