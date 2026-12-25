extends PackChange
## Another number, word, color or picture in a data file of the game:
##
##     {"do": "set", "path": "res://src/data/creatures/mossling.tres", "property": "attack", "value": 12}
##
## A value is written as in JSON: a color is "#aabbcc", a vector [x, y], a resource its path. It has to
## be of the kind that is there, and whatever it names has to exist. So a pack cannot bring the game to
## something that it does not know, and a save made with it opens without it.

const FOLDER := "res://src/data/"
## A save knows everything by its ID, and equips three techniques and an Instinct.
const NEVER: Array[String] = ["id", "is_instinct"]
## Names of other content -> the folder where that is.
const NAMES: Dictionary[String, String] = {
	"affinity": "affinities", "secondary_affinity": "affinities", "strong_against": "affinities", "resists": "affinities",
	"weak_to": "affinities", "status": "statuses", "ends": "statuses", "trait_id": "traits", "temper": "tempers",
	"evolves_to": "creatures", "creature": "creatures", "adaptation_id": "adaptations",
}
## These may not be empty where the game has something.
const NEEDED: Array[String] = ["affinity", "trait_id", "temper", "creature"]
## The game divides by these, or nobody could stand in a battle.
const MORE_THAN_NOTHING: Array[String] = [
	"base_max_hp", "attack", "defense", "speed", "hp_loss_of", "return_seconds", "attack_factor", "speed_factor",
]
const HIGHEST := 10_000.0
## Places in the world lie within this.
const FARTHEST := 100_000.0
const LONGEST_TEXT := 2000
const MOST_PARTS := 200
## A species name is the first name of a friend, and has this much room.
const LONGEST_NAME := 12
const LINKS: Array[String] = ["png", "tres", "wav", "ogg", "mp3"]

var path := ""
var property := ""
var _value: Variant
## Held as long as it is changed, or the engine would forget it and read the old one again.
var _resource: Resource
var _own: Variant


func read(message: Dictionary, added: Dictionary[String, StringName]) -> String:
	if not is_path(message.get("path"), FOLDER, "tres") or not message.get("property") is String or not message.has("value"):
		return "A value has to be in a .tres of src/data/."
	path = message.path
	property = message.property
	key = "%s#%s" % [path, property]
	var file := path.get_file().get_basename()
	if not ResourceLoader.exists(path):
		return NOT_THERE % file
	var resource := load(path)
	var info := _info(resource)
	if info.is_empty():
		return NOT_THERE % ("%s of %s" % [property, file])
	if property in NEVER:
		return "%s of %s cannot be changed." % [property, file]
	var fitting := _fit(message.value, info.type, resource.get(property), info["class_name"], added)
	if fitting.is_empty() or not _is_allowed(fitting[0], resource.get(property), info):
		return "%s of %s cannot be %s." % [property, file, JSON.stringify(message.value).left(40)]
	_value = fitting[0]
	return ""


## Only what the script of the resource exports: its script itself is none of that.
func _info(resource: Resource) -> Dictionary:
	for info in resource.get_property_list():
		if info.name == property and info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE:
			return info
	return {}


func put() -> bool:
	_resource = load(path)
	_own = _resource.get(property)
	_resource.set(property, _made(_value, _own))
	return true


func take_back() -> void:
	_resource.set(property, _own)
	_resource = null


## The value for the game: lists of the same kind as the one that is there, and what is linked.
static func _made(value: Variant, like: Variant) -> Variant:
	if value is Link:
		return load(value.path)
	if value is Array:
		var list: Array = like.duplicate() if like is Array else []
		list.assign(value.map(func(part: Variant) -> Variant: return _made(part, null)))
		return list
	if value is Dictionary:
		var pairs: Dictionary = like.duplicate()
		pairs.clear()
		for name: Variant in value:
			pairs[name] = _made(value[name], null)
		return pairs
	return value


## A resource by its path. It is loaded only when it is needed: the pack itself may add it.
class Link:
	var path: String

	func _init(to: String) -> void:
		path = to


## A value from JSON as this type: [the value], or nothing when it is none. `there` is what the
## game has.
static func _fit(value: Variant, type: int, there: Variant, of_class: StringName, added: Dictionary[String, StringName]) -> Array:
	match type:
		TYPE_INT:
			return [int(value)] if is_whole(value, -FARTHEST, FARTHEST) else []
		TYPE_FLOAT:
			return [float(value)] if is_number(value, -FARTHEST, FARTHEST) else []
		TYPE_BOOL:
			return [value] if value is bool else []
		TYPE_STRING, TYPE_STRING_NAME:
			return [type_convert(value, type)] if value is String and value.length() <= LONGEST_TEXT else []
		TYPE_COLOR:
			return [Color.html(value)] if value is String and value.begins_with("#") and Color.html_is_valid(value) else []
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_RECT2, TYPE_RECT2I:
			return _fit_place(value, type)
		TYPE_OBJECT:
			return [Link.new(value)] if _is_link(value, of_class, added) else []
		TYPE_ARRAY:
			if not value is Array or value.size() > MOST_PARTS or not there.is_typed():
				return []
			var list := []
			for part: Variant in value:
				var fitting := _fit(part, there.get_typed_builtin(), null, there.get_typed_class_name(), added)
				if fitting.is_empty() or fitting[0] is Link:
					return []
				list.append(fitting[0])
			return [list]
		TYPE_DICTIONARY:
			if not value is Dictionary or value.size() > MOST_PARTS or not there.is_typed_value():
				return []
			var pairs := {}
			for name: String in value:
				var fitting := _fit(value[name], there.get_typed_value_builtin(), null, there.get_typed_value_class_name(), added)
				if fitting.is_empty():
					return []
				pairs[type_convert(name, there.get_typed_key_builtin())] = fitting[0]
			return [pairs]
	return []


static func _fit_place(value: Variant, type: int) -> Array:
	var count := 2 if type in [TYPE_VECTOR2, TYPE_VECTOR2I] else 4
	if not value is Array or value.size() != count or not value.all(func(part: Variant) -> bool: return is_number(part, -FARTHEST, FARTHEST)):
		return []
	if count == 2:
		return [type_convert(Vector2(value[0], value[1]), type)]
	return [type_convert(Rect2(value[0], value[1], value[2], value[3]), type)]


## Whether this is the path of something of this class, in the game or added by the pack. What
## could hold a script or a scene is never even loaded.
static func _is_link(value: Variant, of_class: StringName, added: Dictionary[String, StringName]) -> bool:
	var is_ours := LINKS.any(func(ending: String) -> bool: return is_path(value, "res://assets/", ending)) or is_path(value, FOLDER, "tres")
	if not is_ours:
		return false
	if added.has(value):
		return added[value] == of_class
	if not ResourceLoader.exists(value):
		return false
	var other := load(value)
	var script := other.get_script() as Script
	return script.get_global_name() == of_class if script != null else other.is_class(of_class)


## Whether the game can live with this value of the right kind.
func _is_allowed(value: Variant, there: Variant, info: Dictionary) -> bool:
	if not _is_as_hinted(value, info):
		return false
	if (there is String or there is StringName) and not there.is_empty() and value.is_empty() and (there is String or property in NEEDED):
		return false
	if property in MORE_THAN_NOTHING and (value <= 0 or value > HIGHEST):
		return false
	match property:
		"species_name":
			return value.length() <= LONGEST_NAME
		"learnset":
			return _can_battle(value)
		"habitat":
			return value.all(func(place: StringName) -> bool: return FieldJournal.HABITATS.has(place))
		"track":
			return value.is_empty() or TrackLog.KINDS.has(value)
		"after" when path.begins_with(FOLDER + "spawns/"):
			return value.is_empty() or _exists("spawns", value) and value != load(path).id
	if NAMES.has(property):
		var names: Array = value if value is Array else [value]
		return names.all(func(name: StringName) -> bool: return name.is_empty() or _exists(NAMES[property], name) and not (property == "evolves_to" and name == load(path).id))
	return true


static func _exists(folder: String, id: StringName) -> bool:
	return ContentCatalog.folder(folder).has(id)


## The range or the choice that the script gives.
static func _is_as_hinted(value: Variant, info: Dictionary) -> bool:
	var parts: PackedStringArray = info.hint_string.split(",")
	match info.hint:
		PROPERTY_HINT_RANGE:
			return value >= float(parts[0]) and value <= float(parts[1])
		PROPERTY_HINT_ENUM:
			if value is String:
				return value in parts
			for index in parts.size():
				if value == (int(parts[index].get_slice(":", 1)) if ":" in parts[index] else index):
					return true
			return false
		PROPERTY_HINT_FLAGS:
			return value >= 0 and value < 1 << parts.size()
	return true


## From its first level on everybody needs a technique and an Instinct.
static func _can_battle(learnset: Dictionary) -> bool:
	var has := {}
	for move_id: StringName in learnset:
		var move := ContentCatalog.move(move_id)
		if move == null or learnset[move_id] < 1:
			return false
		if learnset[move_id] == 1:
			has[move.is_instinct] = true
	return has.size() == 2
