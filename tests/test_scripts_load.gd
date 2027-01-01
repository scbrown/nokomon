extends SceneTree
## Every script of the game, of its tests and of its tools loads. Godot reads a script only
## when something asks for it, so one that no test runs can stay broken without a word: a
## function that was renamed, or one that two merged changes each brought.
##
## Loading runs nothing of a script but the first values of its static variables. There is no
## exception: no script needs the editor, and those of tools/live/game/, which are added to a
## build from outside, load here as well. One that cannot would be named here with its reason.

const FOLDERS: Array[String] = ["res://src", "res://tests", "res://tools"]

const WHOLE := "extends RefCounted\nfunc one() -> int:\n\treturn 1\n"
const DOUBLED := WHOLE + "func one() -> int:\n\treturn 2\n"
const GONE := "extends RefCounted\nfunc one() -> Dictionary:\n\treturn WorldScenery.no_such_function()\n"
const CUT_OFF := "extends RefCounted\nfunc one() -> int:\n\treturn (1 +\n"

var failures := 0


func _init() -> void:
	# The names of the autoloads are known only after this.
	call_deferred("_run")


func _run() -> void:
	_test_what_counts_as_broken()
	_test_every_script()
	print("scripts load: %d failure(s)" % failures)
	quit(mini(failures, 1))


## The check itself: a script that is well passes, and each kind of broken one does not.
func _test_what_counts_as_broken() -> void:
	# These are meant to be wrong, and the runner takes their errors for those of the test.
	Engine.print_error_messages = false
	var whole := _loads(_script_of(WHOLE))
	var abstract_one := _loads(_script_of("@abstract\n" + WHOLE))
	var doubled := _loads(_script_of(DOUBLED))
	var abstract_doubled := _loads(_script_of("@abstract\n" + DOUBLED))
	var gone := _loads(_script_of(GONE))
	var cut_off := _loads(_script_of(CUT_OFF))
	Engine.print_error_messages = true
	_expect(whole, "a script that is well loads")
	_expect(abstract_one, "an abstract one too")
	_expect(not doubled, "a function that is there twice is found")
	_expect(not abstract_doubled, "in an abstract script too")
	_expect(not gone, "a call of a function that is gone is found")
	_expect(not cut_off, "a script that is cut off is found")
	_expect(not _loads(null), "a file that is no script is found")


func _test_every_script() -> void:
	var count := 0
	for folder in FOLDERS:
		var paths := _scripts_in(folder)
		_expect(not paths.is_empty(), "there are scripts in " + folder)
		for path in paths:
			_expect(_loads(load(path) as GDScript), "%s does not load; the engine says above why" % path)
		count += paths.size()
	print("%d scripts" % count)


## load() gives back a script that did not compile, too; it only cannot be used.
func _loads(script: GDScript) -> bool:
	return script != null and script.can_instantiate()


func _script_of(text: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = text
	script.reload()
	return script


func _scripts_in(folder: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			paths.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		paths.append_array(_scripts_in(folder.path_join(inner)))
	return paths


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
