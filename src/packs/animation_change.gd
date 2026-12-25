extends PackChange
## Another SpriteFrames. The pack says in plain lists which part of which picture is a frame:
##
##     {"do": "animation", "path": "res://assets/gen/x_frames.tres", "animations": {
##         "idle": {"speed": 2.0, "loop": true, "frames": [
##             {"picture": "res://assets/gen/x.png", "part": [0, 0, 32, 32], "long": 1.0}]}}}
##
## The .tres file itself is never in a pack, because the engine would run a script in it.

const FOLDER := "res://assets/"
const MOST_FRAMES := 1000
const FASTEST := 60.0
const LONGEST := 1000.0
const WRONG := "The animation %s makes no sense."

## Path -> the animations that the game has.
static var _own: Dictionary[String, Array] = {}

var path := ""
var _animations := {}
var _new: SpriteFrames
## Held as long as it is changed, or the engine would forget it and read the old one again.
var _frames: SpriteFrames


func read(message: Dictionary, added: Dictionary[String, StringName]) -> String:
	if not is_path(message.get("path"), FOLDER, "tres"):
		return "An animation has to be a .tres in assets/."
	path = message.path
	key = path
	var there: SpriteFrames = null
	if ResourceLoader.exists(path):
		there = load(path) as SpriteFrames
		if there == null:
			return "%s is no animation." % path.get_file()
	if not message.get("animations") is Dictionary or message.animations.is_empty():
		return WRONG % path.get_file()
	_animations = message.animations
	var count := 0
	for animation: Variant in _animations.values():
		if not animation is Dictionary or not is_number(animation.get("speed"), 0.0, FASTEST) or not animation.get("loop") is bool:
			return WRONG % path.get_file()
		if not animation.get("frames") is Array or animation.frames.is_empty():
			return WRONG % path.get_file()
		count += animation.frames.size()
		if count > MOST_FRAMES:
			return "The animation %s is too long." % path.get_file()
		for frame: Variant in animation.frames:
			if not _is_frame(frame, added):
				return WRONG % path.get_file()
	if there != null:
		for name in there.get_animation_names():
			if not _animations.has(String(name)):
				return "The animation %s has no '%s'." % [path.get_file(), name]
	else:
		added[path] = &"SpriteFrames"
	return ""


static func _is_frame(frame: Variant, added: Dictionary[String, StringName]) -> bool:
	if not frame is Dictionary or not is_number(frame.get("long", 1.0), 0.01, LONGEST):
		return false
	if not is_path(frame.get("picture"), FOLDER, "png") or not (added.has(frame.picture) or ResourceLoader.exists(frame.picture)):
		return false
	var part: Variant = frame.get("part")
	if part == null:
		return true
	if not part is Array or part.size() != 4 or not part.all(func(number: Variant) -> bool: return is_whole(number, 0, 1 << 14)):
		return false
	return part[2] > 0 and part[3] > 0


func put() -> bool:
	var fresh := _made()
	if not ResourceLoader.exists(path):
		_new = fresh
		_new.take_over_path(path)
		return true
	_frames = load(path)
	if not _own.has(path):
		_own[path] = _frames.get("animations")
	_frames.set("animations", fresh.get("animations"))
	return true


func take_back() -> void:
	if _new != null:
		_new.resource_path = ""
		_new = null
	elif _own.has(path):
		_frames.set("animations", _own[path])
		_own.erase(path)
	_frames = null


func _made() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var parts := {}
	for name: String in _animations:
		var animation: Dictionary = _animations[name]
		frames.add_animation(name)
		frames.set_animation_speed(name, animation.speed)
		frames.set_animation_loop(name, animation.loop)
		for frame: Dictionary in animation.frames:
			var texture: Texture2D = load(frame.picture)
			if frame.get("part") != null:
				var known := [frame.picture, frame.part]
				if not parts.has(known):
					var atlas := AtlasTexture.new()
					atlas.atlas = texture
					atlas.region = Rect2(frame.part[0], frame.part[1], frame.part[2], frame.part[3])
					parts[known] = atlas
				texture = parts[known]
			frames.add_frame(name, texture, frame.get("long", 1.0))
	return frames
