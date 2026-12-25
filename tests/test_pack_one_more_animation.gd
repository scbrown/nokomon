extends SceneTree
## A pack that gives a SpriteFrames one more animation changes none of the others: each of
## them shows the same parts of the same pictures, in the same order, as long and as fast as
## before, while the pack is on and after it is off. The new ones come first, in the middle
## and last in the alphabet, and show a frame of an animation that was there.
##
## tests/test_animation_growth.py holds the same for the packs and live drawings made from
## a sheet that grew.

const AnimationChange := preload("res://src/packs/animation_change.gd")
const FRAMES: Array[String] = [
	"res://assets/gen/familiar/familiar_frames.tres",
	"res://assets/gen/player/player_frames.tres",
	"res://assets/gen/battle_motion/mossling_frames.tres",
	"res://assets/people/corin_frames.tres",
]
const NEW: Array[String] = ["aaa_drill", "mmm_drill", "zzz_drill"]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for path in FRAMES:
		_test(path)
	print("one more animation in a pack: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _test(path: String) -> void:
	var frames: SpriteFrames = load(path)
	var before := _described(frames)
	var animations := _as_in_a_pack(frames)
	var first: Dictionary = animations[animations.keys()[-1]].frames[0]
	for name in NEW:
		animations[name] = {"speed": 7.0, "loop": true, "frames": [first, {"picture": first.picture, "part": [0, 0, 8, 8]}]}
	var change := AnimationChange.new()
	var why := change.read({"do": "animation", "path": path, "animations": animations}, {})
	_expect(why.is_empty(), "%s: the pack is taken: %s" % [path.get_file(), why])
	_expect(change.put(), "%s: and put in" % path.get_file())
	var now: SpriteFrames = load(path)
	for name in NEW:
		_expect(now.has_animation(name), "%s has %s" % [path.get_file(), name])
	_expect(_described(now, before.keys()) == before, "%s: the others are as they were" % path.get_file())
	change.take_back()
	_expect(_described(load(path)) == before, "%s: and again without the pack" % path.get_file())


## The animations as tools/live/packing.py writes them into a pack: parts of pictures.
static func _as_in_a_pack(frames: SpriteFrames) -> Dictionary:
	var result := {}
	for name in frames.get_animation_names():
		var shown := []
		for index in frames.get_frame_count(name):
			var part := frames.get_frame_texture(name, index) as AtlasTexture
			var box := Rect2i(part.region)
			shown.append({"picture": part.atlas.resource_path, "part": [box.position.x, box.position.y, box.size.x, box.size.y],
				"long": frames.get_frame_duration(name, index)})
		result[String(name)] = {"speed": frames.get_animation_speed(name), "loop": frames.get_animation_loop(name), "frames": shown}
	return result


## Name -> speed, loop, and each frame: its picture, its part and how long it is shown.
static func _described(frames: SpriteFrames, names: Array = []) -> Dictionary:
	var result := {}
	for name in names if not names.is_empty() else Array(frames.get_animation_names()):
		var shown := [frames.get_animation_speed(name), frames.get_animation_loop(name)]
		for index in frames.get_frame_count(name):
			var part := frames.get_frame_texture(name, index) as AtlasTexture
			shown.append([part.atlas.resource_path, part.region, frames.get_frame_duration(name, index)])
		result[StringName(name)] = shown
	return result


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
