extends SceneTree
## Rooms and clearings lie far below or beside the world, and the camera must never show two
## of them at once. Nothing in the game would notice if a new one were put on top of another,
## so this looks at all of them.
##
## It finds them by a rule and not from a list: a script below src/world whose places are
## counted from an ORIGIN of its own, or which has an AREA, is a place. What belongs to it
## is everything that its constants name: SIZE and each rectangle, such as VIEW and DARK.

const FOLDER := "res://src/world"
const WORLD := "the town and the forest"
## A script with one of these says what lies in its place, so it has to be found.
const ASKED: Array[String] = ["has_place", "area_at"]

var failures := 0


func _init() -> void:
	var places := _places()
	_test_found(places)
	_test_rule()
	for problem in overlaps(places):
		_expect(false, problem)
	for place in places:
		print("  %s: %s" % [place, places[place]])
	print("places apart: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Name -> everything that belongs to it, in world units.
func _places() -> Dictionary[String, Rect2]:
	var result: Dictionary[String, Rect2] = {WORLD: Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)}
	for path in _scripts_in(FOLDER):
		var script: GDScript = load(path)
		var area := area_of(script)
		# The pool counts from an ORIGIN too, but it lies in the forest and is a part of it. A
		# room that somebody can be asked to be in is none, wherever it was put.
		var is_part := result[WORLD].has_point(area.position) and not _is_asked(script)
		if area.has_area() and not is_part:
			result[path.get_file().get_basename()] = area
	return result


## What a script says about a place of its own, or nothing.
static func area_of(script: GDScript) -> Rect2:
	var constants := script.get_script_constant_map()
	if constants.get("AREA") is Rect2:
		return constants["AREA"]
	if not constants.get("ORIGIN") is Vector2:
		return Rect2()
	var local := Rect2()
	var size: Variant = constants.get("SIZE")
	if size is Vector2:
		local.size = size
	elif size is int or size is float:
		local.size = Vector2.ONE * size / ExplorationWorld.PIXEL
	for value: Variant in constants.values():
		for area in _rectangles(value):
			local = area if not local.has_area() else local.merge(area)
	return Rect2(constants["ORIGIN"] + local.position * ExplorationWorld.PIXEL, local.size * ExplorationWorld.PIXEL)


static func _rectangles(value: Variant) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if value is Rect2:
		result.append(value)
	elif value is Array:
		for part: Variant in value:
			result.append_array(_rectangles(part))
	elif value is Dictionary:
		result.append_array(_rectangles(value.values()))
	return result


## A line with both names for every two that touch.
static func overlaps(places: Dictionary[String, Rect2]) -> PackedStringArray:
	var result: PackedStringArray = []
	var names := places.keys()
	for index in names.size():
		for other: String in names.slice(index + 1):
			if places[names[index]].intersects(places[other]):
				result.append("%s and %s lie on top of each other: %s, %s" % [names[index], other, places[names[index]], places[other]])
	return result


## Whoever can be asked for its place is measured, and those that a player can walk into
## today are among them.
func _test_found(places: Dictionary[String, Rect2]) -> void:
	for path in _scripts_in(FOLDER):
		var script: GDScript = load(path)
		if _is_asked(script):
			_expect(places.has(path.get_file().get_basename()), "%s has an ORIGIN and a SIZE to measure" % path)
	for id: String in ["clinic_inside", "den_inside", "icehouse_inside", "glade_inside", "pond_inside", "fen_inside", "farms_layout"]:
		_expect(places.has(id), "%s is found" % id)
	_expect(places.has("glade_inside") and places["glade_inside"].encloses(
		Rect2(GladeInside.at(GladeInside.AROUND.position), GladeInside.AROUND.size * GladeInside.PIXEL)
	), "with the trees around it")


static func _is_asked(script: GDScript) -> bool:
	return script.get_script_method_list().any(func(method: Dictionary) -> bool: return method.name in ASKED)


## Two that lie on each other are both named, and two that only touch are not.
func _test_rule() -> void:
	var found := overlaps({"one": Rect2(0, 0, 10, 10), "two": Rect2(9, 9, 10, 10), "three": Rect2(19, 0, 5, 5)})
	_expect(found.size() == 1 and found[0].contains("one") and found[0].contains("two"), "both names: %s" % [found])
	var copy := GDScript.new()
	copy.source_code = "const ORIGIN := Vector2(30, 60)\nconst SIZE := Vector2(10, 10)\nconst VIEWS := {0: Rect2(-5, 0, 10, 10)}\n"
	copy.reload()
	_expect(area_of(copy) == Rect2(15, 60, 45, 30), "all that is shown counts: %s" % area_of(copy))


static func _scripts_in(folder: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in ResourceLoader.list_directory(folder):
		var path := folder.path_join(file.trim_suffix("/"))
		if file.ends_with("/"):
			result.append_array(_scripts_in(path))
		elif file.ends_with(".gd"):
			result.append(path)
	return result


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
