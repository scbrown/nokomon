extends RefCounted
## Changes code while it runs, and whole files of data: animations, points for hats.
##
## A script stays the same object and gets another text, so everybody who uses it goes on with
## the new one, and every value stays. Three things the engine does not do by itself in a
## release build, and this does:
##
## - A script with other variables than before makes the engine read past the end of the
##   objects that are there, and the game is gone. So they are taken off the script first and
##   put back with their values. That needs them all, see _objects_of().
## - Static variables would be empty afterwards.
## - A constant is written into every script that uses it. Those are made anew as well.
##
## What a script waits for in an `await` while it is replaced never goes on.

const CODE := "res://src/"
## So long a changed script must run without a new error, or it goes back.
const TRIAL_MSEC := 5000
## So many scripts are too many to change before an answer is due.
const MANY := 8

## Functions that the engine calls by itself, and what lets it.
const BY_THEMSELVES: Dictionary[String, String] = {
	"_process": "set_process", "_physics_process": "set_physics_process", "_input": "set_process_input",
	"_shortcut_input": "set_process_shortcut_input", "_unhandled_input": "set_process_unhandled_input",
	"_unhandled_key_input": "set_process_unhandled_key_input",
}

var link: Node
## The scripts of the game that are loaded, by path. Found anew for each change.
var _scripts: Dictionary[String, GDScript] = {}
## Path -> {"source": what was there before, "until": msec}.
var _watched: Dictionary[String, Dictionary] = {}
## Errors that came before the change say nothing about it.
var _known: Dictionary[String, bool] = {}
var _bad: Dictionary = {}
## The names of variables, by script, for the search for objects.
var _variables: Dictionary[Script, PackedStringArray] = {}


func _init(the_link: Node) -> void:
	link = the_link


## Whether the game has its code as text.
func has_sources() -> bool:
	return not (load("res://src/view/pixel_view.gd") as GDScript).source_code.is_empty()


func change(path: String, source: String) -> Dictionary:
	if source.is_empty():
		return link.no("There is nothing in it.")
	match path.get_extension():
		"gd":
			return await _change_script(path, source, true)
		"tres":
			return _change_resource(path, source)
		"json":
			return _change_json(path, source)
	return link.no("Only .gd, .tres and .json files can be changed this way.")


## Call it in every frame.
func watch() -> void:
	if not _bad.is_empty():
		var trouble := _bad
		_bad = {}
		_go_back(trouble)
	for path: String in _watched.keys():
		if Time.get_ticks_msec() > _watched[path].until:
			_watched.erase(path)


## An error that comes for the first time while a change is new is taken for its fault.
func note_trouble(trouble: Dictionary) -> void:
	if _watched.is_empty():
		_known[trouble.text] = true
	elif not _known.has(trouble.text):
		_bad = trouble


func _go_back(trouble: Dictionary) -> void:
	# The one that it names, or the latest.
	var path: String = trouble.path if _watched.has(trouble.path) else _watched.keys()[-1]
	var before: String = _watched[path].source
	_watched.erase(path)
	# The same error once more, from the frames in between, is not the fault of another change.
	link.ears.take()
	_change_script(path, before)
	_watched.erase(path)
	link.ears.take()
	_bad = {}
	_tell_back(path, trouble.line, trouble.text)


func _tell_back(path: String, line: int, text: String) -> void:
	link.send({"trouble": {
		"text": "It is as it was before, because of this error: " + text, "path": path, "line": line, "back": true,
	}})


## With `is_asked` the workshop waits for an answer, and this may take more than one frame.
func _change_script(path: String, source: String, is_asked := false) -> Dictionary:
	if not ResourceLoader.exists(path):
		if not link.lay_over({path: source.to_utf8_buffer()} as Dictionary[String, PackedByteArray]) or load(path) == null:
			return link.no(_what_was_wrong("It does not compile."))
		return link.yes({"new": true})
	var script: GDScript = load(path)
	if script.source_code.is_empty():
		if not link.unknown_class.is_empty():
			return link.no("This build is older than the code and does not know %s. Build it anew." % link.unknown_class)
		return link.no("This game was started without %s, so its code cannot be changed." % link.SOURCES)
	if script.source_code == source:
		return link.yes({"same": true})
	# What was wrong before is not the fault of this.
	link._tell_trouble()
	var trial := try_out(script, source)
	if trial == null:
		return link.no(_what_was_wrong("It does not compile."))
	_find_scripts()
	var before := script.source_code
	var constants := _other_constants(script, trial)
	var is_other_layout := _layout(script) != _layout(trial)
	var is_late := is_asked and is_other_layout and _family(script).size() > MANY
	if is_late:
		await link.answer_early()
	var lost := _put(script, source, is_other_layout)
	if not script.can_instantiate():
		var why := _what_was_wrong("It does not work in the place of the old one.")
		_put(script, before, true)
		link.ears.take()
		if is_late:
			_tell_back(path, 0, why)
		return link.no(why)
	link.lay_over({path: source.to_utf8_buffer()} as Dictionary[String, PackedByteArray])
	var also := _renew_users(script, constants)
	_watched[path] = {"source": before, "until": Time.get_ticks_msec() + TRIAL_MSEC}
	link.pictures.redraw()
	var answer := {"also": also}
	if lost > 0:
		answer["lost"] = lost
	return link.yes(answer)


## Compile a text in the place of a script and leave that as it is. Null when it does not compile.
static func try_out(script: GDScript, source: String) -> GDScript:
	var path := script.resource_path
	var trial := GDScript.new()
	trial.take_over_path(path)
	trial.source_code = source
	var result := trial.reload()
	script.take_over_path(path)
	return trial if result == OK else null


## The first error that was heard, with its line.
func _what_was_wrong(otherwise: String) -> String:
	for trouble: Dictionary in link.ears.take():
		return "Line %d: %s" % [trouble.line, trouble.text.trim_prefix("Parse Error: ")]
	return otherwise


## Give a script another text. With `is_other_layout` its variables are not the same as before.
## Returns how many objects could not be put back.
func _put(script: GDScript, source: String, is_other_layout: bool) -> int:
	if not is_other_layout:
		var kept := _statics([script])
		script.source_code = source
		script.reload(true)
		_bring_statics(kept)
		return 0
	var family := _family(script)
	var kept := _statics(family)
	var objects := _objects_of(family)
	var values: Array[Dictionary] = []
	var scripts: Array[Script] = []
	var had: Dictionary[Script, PackedStringArray] = {}
	for object in objects:
		var own: Script = object.get_script()
		if not had.has(own):
			had[own] = _run_by_themselves(own)
		var mine := {}
		for name in _names(own):
			mine[name] = object.get(name)
		scripts.append(own)
		values.append(mine)
	for object in objects:
		object.set_script(null)
	# An object is put on a script by a call of _init() without arguments. So while that is
	# done they do nothing, and nothing begins anew. Setters rest as well: they would do
	# their work with variables that are not back yet.
	var texts: Dictionary[GDScript, String] = {}
	for member in _with_bases(family):
		texts[member] = source if member == script else member.source_code
	for member in texts:
		member.source_code = at_rest(texts[member])
		member.reload(true)
	var lost := 0
	_variables.clear()
	for index in objects.size():
		objects[index].set_script(scripts[index])
		if objects[index].get_script() == null:
			lost += 1
			continue
		for name: String in values[index]:
			objects[index].set(name, values[index][name])
	for member in texts:
		member.source_code = texts[member]
		member.reload(true)
	_bring_statics(kept)
	for index in objects.size():
		_start_new(objects[index], had[scripts[index]])
	return lost


## A function such as _process() runs by itself, if the object had it from the beginning. Those that
## the game has switched off stay so.
func _start_new(object: Object, had: PackedStringArray) -> void:
	var node := object as Node
	if node == null or not node.is_node_ready() or node.get_script() == null:
		return
	for function in _run_by_themselves(node.get_script()):
		if not function in had:
			node.call(BY_THEMSELVES[function], true)


func _run_by_themselves(script: Script) -> PackedStringArray:
	var functions: PackedStringArray = []
	for method in script.get_script_method_list():
		if BY_THEMSELVES.has(method.name):
			functions.append(method.name)
	return functions


## The same text with constructors that do nothing, whatever they are given, and without setters and
## getters. The lines keep their numbers.
static func at_rest(source: String) -> String:
	var lines := source.split("\n")
	# How far in the constructor or variable stands whose lines are left out, or -1.
	var left_out := -1
	var has_accessors := RegEx.create_from_string("^\\s*(@\\w+(\\(.*\\))? )*(static )?var .*:$")
	for index in lines.size():
		var line := lines[index]
		var bare := line.strip_edges(true, false)
		var depth := line.length() - bare.length()
		# The end of a list of arguments stands as far out as its beginning.
		if not bare.is_empty() and not bare.begins_with("#") and not bare.begins_with(")") and depth <= left_out:
			left_out = -1
		if left_out >= 0:
			lines[index] = ""
		elif bare.begins_with("func _init("):
			left_out = depth
			lines[index] = line.left(depth) + "func _init(..._all: Array) -> void: pass"
		elif has_accessors.search(line) != null and not "func(" in line:
			left_out = depth
			lines[index] = line.trim_suffix(":")
	return "\n".join(lines)


## All that decides where a value lies in an object: the variables of the script and of its
## inner classes.
func _layout(script: GDScript) -> Array:
	var layout := []
	for property in script.get_script_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			layout.append([property.name, property.type, property["class_name"]])
	for inner in _inner_classes(script):
		layout.append(_layout(inner))
	return layout


func _inner_classes(script: GDScript) -> Array[GDScript]:
	var found: Array[GDScript] = []
	var constants := script.get_script_constant_map()
	for name: StringName in constants:
		var value: Variant = constants[name]
		# Not with `as`: a release build lets a number through. A preloaded script is a constant
		# as well, and has a file of its own.
		if value is GDScript and value.resource_path.get_extension() != "gd":
			found.append(value)
	return found


## Names of the constants that are not what they were.
func _other_constants(old: GDScript, new: GDScript) -> PackedStringArray:
	var other: PackedStringArray = []
	var before := old.get_script_constant_map()
	var after := new.get_script_constant_map()
	for name: StringName in before:
		if before[name] is Object and after.get(name) is Object:
			continue
		if not after.has(name) or not is_same(typeof(before[name]), typeof(after[name])) or before[name] != after[name]:
			other.append(name)
	return other


## The scripts that have one of these constants written into them. Returns their paths.
func _renew_users(script: GDScript, constants: PackedStringArray) -> PackedStringArray:
	var renewed: PackedStringArray = []
	if constants.is_empty():
		return renewed
	var name := String(script.get_global_name())
	var used := RegEx.create_from_string("\\b(%s)\\b" % "|".join(constants))
	for path in _scripts:
		var other := _scripts[path]
		if other == script:
			continue
		var knows := other.source_code.contains(script.resource_path) or not name.is_empty() and other.source_code.contains(name)
		if (knows or _extends(other, script)) and used.search(other.source_code) != null:
			_put(other, other.source_code, false)
			renewed.append(path)
	return renewed


func _find_scripts() -> void:
	_scripts.clear()
	_variables.clear()
	var folders: PackedStringArray = [CODE]
	while not folders.is_empty():
		var folder := folders[-1]
		folders.remove_at(folders.size() - 1)
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with("/"):
				folders.append(folder + file)
			elif file.ends_with(".gd") and ResourceLoader.has_cached(folder + file):
				var script := load(folder + file) as GDScript
				if script != null and not script.source_code.is_empty():
					_scripts[folder + file] = script


static func _extends(script: Script, base: Script) -> bool:
	var above := script.get_base_script()
	while above != null:
		if above == base:
			return true
		above = above.get_base_script()
	return false


## The script, its inner classes, and all that extend it, each after what it extends.
func _family(script: GDScript) -> Array[GDScript]:
	var family: Array[GDScript] = [script]
	family.append_array(_inner_classes(script))
	for path in _scripts:
		if _extends(_scripts[path], script):
			family.append(_scripts[path])
	family.sort_custom(func(left: GDScript, right: GDScript) -> bool: return _depth(left) < _depth(right))
	return family


static func _depth(script: Script) -> int:
	var depth := 0
	while script.get_base_script() != null:
		script = script.get_base_script()
		depth += 1
	return depth


## Those of them that have a file, and whatever they extend.
func _with_bases(family: Array[GDScript]) -> Array[GDScript]:
	var all: Array[GDScript] = []
	for member in family:
		var line: Array[GDScript] = []
		var one: GDScript = member
		while one != null:
			if one.resource_path.get_extension() == "gd" and not one in all:
				line.push_front(one)
			one = one.get_base_script()
		all.append_array(line)
	return all


## Every object of one of these scripts that can be found: from the nodes and the static
## variables through all variables of scripts, lists and dictionaries. What only
## a function that waits still knows is not among them.
func _objects_of(family: Array[GDScript]) -> Array[Object]:
	var found: Array[Object] = []
	var seen: Dictionary[int, bool] = {}
	var open: Array = []
	open.append_array(all_nodes())
	for path in _scripts:
		for name in _static_names(_scripts[path]):
			open.append(_scripts[path].get(name))
	while not open.is_empty():
		var value: Variant = open.pop_back()
		match typeof(value):
			TYPE_ARRAY:
				if value.get_typed_builtin() in [TYPE_NIL, TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
					open.append_array(value)
			TYPE_DICTIONARY:
				open.append_array(value.keys())
				open.append_array(value.values())
			TYPE_CALLABLE, TYPE_SIGNAL:
				open.append(value.get_object())
			TYPE_OBJECT:
				# One of the page would take every call for one of its own functions.
				if not is_instance_valid(value) or value is JavaScriptObject or seen.has(value.get_instance_id()):
					continue
				seen[value.get_instance_id()] = true
				var own := value.get_script() as Script
				if own == null:
					continue
				if own in family:
					found.append(value)
				for name in _names(own):
					var held: Variant = value.get(name)
					if typeof(held) in [TYPE_ARRAY, TYPE_DICTIONARY, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_OBJECT]:
						open.append(held)
	return found


func all_nodes() -> Array[Node]:
	var nodes: Array[Node] = [link.get_tree().root]
	var index := 0
	while index < nodes.size():
		nodes.append_array(nodes[index].get_children(true))
		index += 1
	return nodes


func _names(script: Script) -> PackedStringArray:
	if not _variables.has(script):
		var names: PackedStringArray = []
		for property in script.get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(property.name)
		_variables[script] = names
	return _variables[script]


## Only the text knows them.
static func _static_names(script: GDScript) -> PackedStringArray:
	var names: PackedStringArray = []
	for found in RegEx.create_from_string("(?m)^static var (\\w+)").search_all(script.source_code):
		names.append(found.get_string(1))
	return names


func _statics(scripts: Array[GDScript]) -> Dictionary[GDScript, Dictionary]:
	var kept: Dictionary[GDScript, Dictionary] = {}
	for script in scripts:
		var mine := {}
		for name in _static_names(script):
			mine[name] = script.get(name)
		kept[script] = mine
	return kept


func _bring_statics(kept: Dictionary[GDScript, Dictionary]) -> void:
	for script in kept:
		for name in _static_names(script):
			if kept[script].has(name):
				script.set(name, kept[script][name])


## A file of data as a whole. It is read into the resource that is there, so that whoever
## holds that has the new one.
func _change_resource(path: String, source: String) -> Dictionary:
	link._tell_trouble()
	var trial: String = link.WORK + "trial.tres"
	FileAccess.open(trial, FileAccess.WRITE).store_string(source)
	var fresh := ResourceLoader.load(trial, "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(trial)
	if fresh == null:
		return link.no(_what_was_wrong("It cannot be read."))
	var there: Resource = load(path) if ResourceLoader.exists(path) else null
	if there != null and (there.get_class() != fresh.get_class() or there.get_script() != fresh.get_script()):
		return link.no("It is another kind of thing than what is there: %s." % there.get_class())
	link.lay_over({path: source.to_utf8_buffer()} as Dictionary[String, PackedByteArray])
	if there == null:
		return link.yes({"new": true})
	for property in fresh.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE and not property.name in ["script", "resource_path", "resource_local_to_scene"]:
			there.set(property.name, fresh.get(property.name))
	there.emit_changed()
	if there is SpriteFrames:
		_play_on(there)
	link.pictures.forget_made()
	link.pictures.redraw()
	return link.yes()


## Whoever is in the middle of an animation goes on with it.
func _play_on(frames: SpriteFrames) -> void:
	for node in all_nodes():
		var sprite := node as AnimatedSprite2D
		if sprite == null or sprite.sprite_frames != frames:
			continue
		var animation := sprite.animation
		if not frames.has_animation(animation):
			animation = frames.get_animation_names()[0]
		var was_playing := sprite.is_playing()
		var frame := mini(sprite.frame, frames.get_frame_count(animation) - 1)
		sprite.play(animation)
		sprite.frame = maxi(frame, 0)
		if not was_playing:
			sprite.pause()


func _change_json(path: String, source: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(source) != OK:
		return link.no("Line %d: %s" % [json.get_error_line(), json.get_error_message()])
	link.lay_over({path: source.to_utf8_buffer()} as Dictionary[String, PackedByteArray])
	if path == AttachmentPoints.DATA_PATH:
		AttachmentPoints._data = {}
	link.pictures.redraw()
	return link.yes()
