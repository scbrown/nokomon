class_name MovedPicture
extends RefCounted
## A pose made from a picture that must stay as it was drawn. The picture is squashed or
## stretched and leans over its feet. Whole pixels are left out, repeated or moved, so
## there is no pixel in the pose that is not in the picture.

## For each pose: its width and height, and how far the top leans to the front as a
## share of the height. Creatures are drawn looking left, so the front is left.
const POSES: Dictionary[StringName, Array] = {
	&"windup": [1.08, 0.86, -0.12],
	&"strike": [1.06, 0.96, 0.26],
	&"hit": [0.96, 0.94, -0.24],
	&"instinct": [0.94, 1.1, 0.0],
	&"spent": [1.14, 0.6, 0.08],
}
## How the two of them stand ready, frame by frame: width, height and lean as above, and
## seconds. Ampust crouches with its head low, sinks and pushes itself forward again.
## Srmimilghel has no feet to shift and rocks from one lower corner to the other.
const STANCES: Dictionary[StringName, Array] = {
	&"ampust": [[1.06, 0.86, 0.14, 0.2], [1.1, 0.8, 0.12, 0.16], [1.08, 0.84, 0.2, 0.18], [1.05, 0.88, 0.22, 0.2], [1.04, 0.91, 0.16, 0.14]],
	&"srmimilghel": [[1.04, 0.94, 0.1, 0.16], [1.08, 0.88, 0.04, 0.12], [1.04, 0.94, -0.06, 0.16], [0.98, 1.03, 0.02, 0.12]],
}
## The two of these frames that a player sees who wants less motion, and their seconds.
const CALM: Dictionary[StringName, Array] = {&"ampust": [0, 1], &"srmimilghel": [0, 1]}
const CALM_SECONDS := 0.9
## Room around the picture for all of them, as a share of its longer side.
const ROOM := 0.35

static var _made: Dictionary[String, MovedPicture] = {}

var texture: ImageTexture
## The size of the picture itself and the empty edge that the pose has around it.
var size: Vector2
var margin: int

var _factors: Vector2
var _lean: float
## What is drawn in the picture. The middle of its lower edge stays where it is.
var _used: Rect2i


## Made once for each picture and pose.
static func of(picture: Texture2D, pose: StringName) -> MovedPicture:
	return _make(picture, POSES[pose])


## The frames of a stance: "stance", or "calm" for the two slow ones.
static func stance_of(id: StringName, stance: StringName) -> Array:
	if stance != &"calm":
		return STANCES[id]
	return CALM[id].map(func(frame: int) -> Array: return STANCES[id][frame].slice(0, 3) + [CALM_SECONDS])


static func standing(picture: Texture2D, id: StringName, stance: StringName, frame: int) -> MovedPicture:
	return _make(picture, stance_of(id, stance)[frame])


static func _make(picture: Texture2D, change: Array) -> MovedPicture:
	var key := "%s %s" % [picture.resource_path, change.slice(0, 3)]
	if not _made.has(key):
		_made[key] = MovedPicture.new(picture.get_image(), change)
	return _made[key]


func _init(picture: Image, change: Array) -> void:
	_factors = Vector2(change[0], change[1])
	_lean = change[2]
	size = picture.get_size()
	_used = picture.get_used_rect()
	# Even, so that a fine picture that shows every second pixel shows the same ones.
	margin = 2 * ceili(maxf(_used.size.x, _used.size.y) * ROOM / 2)
	var body := picture.get_region(_used)
	body.convert(Image.FORMAT_RGBA8)
	var drawn := Vector2i((Vector2(_used.size) * _factors).round())
	body.resize(drawn.x, drawn.y, Image.INTERPOLATE_NEAREST)
	var result := Image.create_empty(
		picture.get_width() + 2 * margin, picture.get_height() + 2 * margin, false, Image.FORMAT_RGBA8
	)
	var feet := _feet() + Vector2i.ONE * margin
	for row in drawn.y:
		var height := drawn.y - 1 - row
		result.blit_rect(
			body, Rect2i(0, row, drawn.x, 1), Vector2i(feet.x - drawn.x / 2 - roundi(height * _lean), feet.y - 1 - height)
		)
	texture = ImageTexture.create_from_image(result)


## Where a point of the picture is in the pose, without the edge.
func moved(point: Vector2) -> Vector2:
	var feet := Vector2(_feet())
	var from_feet := (point - feet) * _factors
	return (feet + from_feet + Vector2(from_feet.y * _lean, 0)).round()


func _feet() -> Vector2i:
	return Vector2i(_used.position.x + _used.size.x / 2, _used.end.y)


## The pictures are others now, so make all of these anew.
static func forget() -> void:
	_made.clear()
