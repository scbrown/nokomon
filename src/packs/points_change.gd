class_name PointsChange
extends PackChange
## Where hats and scarves sit, for some creatures or accessories. Only what differs is in the
## pack, so that two of them can change different creatures:
##
##     {"do": "points", "path": "res://assets/gen/creature_points.json",
##         "points": {"creatures": {"mossling": {"idle": {"head": [[15, 7]], "neck": [[13, 14]]}}}}}

const WRONG := "The places for hats make no sense: %s."
const FARTHEST := 4096.0

var _points := {}
## Section -> name -> what the game has.
var _own := {}


func read(message: Dictionary, _added: Dictionary[String, StringName]) -> String:
	if message.get("path") != AttachmentPoints.DATA_PATH or not message.get("points") is Dictionary:
		return "Only creature_points.json says where hats sit."
	_points = message.points
	var count := 0
	for section: String in _points:
		if not AttachmentPoints.data().has(section) or not _points[section] is Dictionary:
			return WRONG % section
		for name: String in _points[section]:
			if not AttachmentPoints.data()[section].has(name):
				return NOT_THERE % name
			if not _is_like(_points[section][name], AttachmentPoints.data()[section][name]):
				return WRONG % name
			count += 1
	if count == 0:
		return WRONG % "nothing"
	key = message.path
	return ""


## Whether a value has the form of the one that is there. A save says who wears what, and has to open
## with the pack and without it. So nobody gets or loses a head or a neck, and a hat stays a hat.
static func _is_like(value: Variant, there: Variant) -> bool:
	if there is Dictionary:
		return value is Dictionary and value.size() <= there.size() * 4 and there.keys().all(func(name: String) -> bool:
			return value.has(name) and _is_like(value[name], there[name])
		) and value.keys().all(func(name: String) -> bool:
			return there.has(name) or there.values().any(func(other: Variant) -> bool: return other is Dictionary and _is_like(value[name], other))
		)
	if there is Array:
		if not value is Array or value.is_empty() or there.is_empty():
			return false
		if there.all(func(part: Variant) -> bool: return part is float):
			return value.size() == there.size() and value.all(func(part: Variant) -> bool: return is_whole(part, -FARTHEST, FARTHEST))
		# One place for each frame, or nothing where the frame hides it. The first says whether there is
		# a head or a neck at all.
		return value.size() <= 1000 and (value[0] == null) == (there[0] == null) and value.all(func(part: Variant) -> bool:
			return part == null or part is Array and part.size() == 2 and part.all(func(number: Variant) -> bool: return is_whole(number, -FARTHEST, FARTHEST))
		)
	if there is String:
		return value is String and value == there
	return is_whole(value, -FARTHEST, FARTHEST)


func meets(other: PackChange) -> bool:
	return other is PointsChange and _points.keys().any(func(section: String) -> bool:
		return _points[section].keys().any(func(name: String) -> bool: return other._points.get(section, {}).has(name))
	)


func put() -> bool:
	_own = {}
	for section: String in _points:
		_own[section] = {}
		for name: String in _points[section]:
			_own[section][name] = AttachmentPoints.data()[section][name]
			AttachmentPoints.data()[section][name] = _points[section][name]
	return true


func take_back() -> void:
	for section: String in _own:
		for name: String in _own[section]:
			AttachmentPoints.data()[section][name] = _own[section][name]
	_own = {}
