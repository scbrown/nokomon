extends SceneTree
## The people of Brassleaf and the farms: standing poses, walking, portraits, and
## the shared world palette.

const DIRECTIONS: Array[String] = ["down", "up", "left", "right"]
const PEOPLE: Array[String] = ["corin", "doctor", "mill_keeper", "ice_keeper", "elder", "porter", "child", "farmer", "orchardist", "farmhand", "milliner", "gatherer"]
## Whoever only ever stands has no walk.
const WALKERS: Array[String] = ["corin", "mill_keeper", "elder", "porter", "child", "farmer", "orchardist", "farmhand"]
const PORTRAITS: Array[String] = ["corin", "doctor", "mill_keeper", "milliner"]
## The row of the outline under the player's soles while standing, counted from the top.
const GROUND_ROW := 22

var failures := 0
var palette: Array[Color] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var swatches := _image("res://assets/gen/earthy_swatches.png")
	for x in range(0, swatches.get_width(), 4):
		palette.append(swatches.get_pixel(x, 0))
	for id in PEOPLE:
		_check_person(id)
	for id in WALKERS:
		_check_walk(id)
	for id in PORTRAITS:
		var portrait := _image("res://assets/gen/%s_portrait.png" % id)
		_expect(portrait.get_size() == Vector2i(48, 48), id + " portrait is 48 px")
		_expect(portrait.get_pixel(0, 0).a == 0.0, id + " portrait has a clear corner")
		_check_colors(portrait, id + " portrait")
	if failures == 0:
		print("People sprite tests passed.")
	quit(failures)


func _check_person(id: String) -> void:
	var frames: SpriteFrames = load("res://assets/people/%s_frames.tres" % id)
	var poses: Array[PackedByteArray] = []
	for direction in DIRECTIONS:
		var animation := "idle_" + direction
		_expect(frames.get_frame_count(animation) == 1, "%s has one %s pose" % [id, animation])
		var pose := frames.get_frame_texture(animation, 0).get_image()
		var label := "%s %s" % [id, direction]
		_expect(pose.get_size() == Vector2i(24, 24), label + " is 24 px")
		_expect(pose.get_used_rect().end.y == GROUND_ROW + 1, label + " stands on the player's ground row")
		_expect(not poses.has(pose.get_data()), label + " is its own drawing")
		poses.append(pose.get_data())
		_check_colors(pose, label)


func _check_walk(id: String) -> void:
	var frames: SpriteFrames = load("res://assets/people/%s_frames.tres" % id)
	for direction in DIRECTIONS:
		var animation := "walk_" + direction
		var label := "%s %s" % [id, animation]
		_expect(frames.get_frame_count(animation) == 4, label + " has four beats")
		var beats: Array[PackedByteArray] = []
		for index in 4:
			var beat := frames.get_frame_texture(animation, index).get_image()
			beats.append(beat.get_data())
			_check_colors(beat, label)
		_expect(beats[0] == beats[2], label + " passes through standing")
		_expect(beats[1] != beats[0] and beats[3] != beats[0] and beats[1] != beats[3], label + " has two steps")


## Every pixel is clear or exactly one of the world colors.
func _check_colors(image: Image, label: String) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a > 0.0 and not palette.has(color):
				_expect(false, "%s uses %s, which is not a world color" % [label, color.to_html()])
				return


func _image(path: String) -> Image:
	return (load(path) as Texture2D).get_image()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
