extends SceneTree
## Checks a sound pack, and lists what a voice may speak. See SoundPack.
##
##     godot --headless --path . --script res://scripts/sound_pack.gd -- lines FILE
##     godot --headless --path . --script res://scripts/sound_pack.gd -- list FOLDER [FILE]
##     godot --headless --path . --script res://scripts/sound_pack.gd -- copy FOLDER NEW_FOLDER
##
## `lines` writes every line of Narration with its name and length, for the person who
## records them. `list` writes the names, lengths and fingerprints of a pack to
## scripts/sound_pack.json, the only thing about a pack that is kept in the repository.
## `copy` is for scripts/build_game.sh: it copies a pack so that Godot puts its files into
## the game as they are, with their list. A file that is no sound, or whose name the game
## does not know, is an error, because nobody would ever hear it.

const CHOSEN := "res://scripts/sound_pack.json"
## Godot copies a file with this beside it instead of importing it.
const KEEP := "[remap]\n\nimporter=\"keep\"\n"
## Letters in a second of calm reading.
const PACE := 14.0


func _init() -> void:
	# The other scripts are ready only after this one.
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var problems: PackedStringArray = ["usage: lines FILE | list FOLDER [FILE] | copy FOLDER NEW_FOLDER"]
	if arguments.size() >= 2:
		match arguments[0]:
			"lines":
				problems = _write(arguments[1], lines_page())
			"list":
				problems = new_list(arguments[1], arguments[2] if arguments.size() > 2 else CHOSEN)
			"copy" when arguments.size() == 3:
				problems = new_copy(arguments[1], arguments[2])
	for problem in problems:
		printerr("ERROR: " + problem)
	quit(mini(problems.size(), 1))


static func lines_page() -> String:
	var rows: PackedStringArray = []
	var letters := 0
	for line in Narration.lines():
		var words: String = Narration.lines()[line]
		letters += words.length()
		rows.append("| `%s` | %d | %.0f | %s |" % [line, words.length(), ceilf(words.length() / PACE), words])
	return (
		"# What a voice may speak\n\nWritten by `scripts/sound_pack.gd`. A recording has the name of its line, such as\n"
		+ "`%s.ogg`; `.mp3` and `.wav` work too. The seconds are an estimate for calm reading.\n\n" % Narration.lines().keys()[0]
		+ "%d lines, %d letters, about %.0f minutes.\n\n" % [rows.size(), letters, ceilf(letters / PACE / 60.0)]
		+ "| Name | Letters | Seconds | Words |\n| --- | --- | --- | --- |\n" + "\n".join(rows) + "\n"
	)


## Everything that a pack may hold.
static func names() -> PackedStringArray:
	var result: PackedStringArray = []
	for folder in ResourceLoader.list_directory(Sound.FOLDER):
		for file in ResourceLoader.list_directory(Sound.FOLDER + folder):
			result.append(folder + file.get_basename())
	for line in Narration.lines():
		result.append(line)
	return result


## Path -> what is wrong with it; "" for a good one. What is no sound file, such as a
## licence, is left out.
static func check(folder: String) -> Dictionary[String, String]:
	var known := names()
	var result: Dictionary[String, String] = {}
	var found := {}
	for path in _files_in(folder, ""):
		var name := path.get_basename()
		if not path.get_extension() in SoundPack.ENDINGS:
			continue
		if not name in known:
			result[path] = "the game knows no sound of this name"
		elif found.has(name):
			result[path] = "there is another file for the same name"
		elif SoundPack.decode(FileAccess.get_file_as_bytes(folder.path_join(path)), path.get_extension()) == null:
			result[path] = "this is no sound"
		else:
			result[path] = ""
		found[name] = true
	return result


## Name -> length and fingerprint, for good files.
static func describe(folder: String, paths: Array) -> Dictionary:
	var result := {}
	for path: String in paths:
		var file := folder.path_join(path)
		var stream := SoundPack.decode(FileAccess.get_file_as_bytes(file), path.get_extension())
		result[path.get_basename()] = {"seconds": snappedf(stream.get_length(), 0.01), "sha256": FileAccess.get_sha256(file)}
	return result


static func new_list(folder: String, to: String) -> PackedStringArray:
	var files := check(folder)
	var problems := _problems(folder, files)
	return problems if not problems.is_empty() else _write(to, _as_text(describe(folder, files.keys())))


static func new_copy(folder: String, to: String) -> PackedStringArray:
	var files := check(folder)
	var problems := _problems(folder, files)
	if not problems.is_empty():
		return problems
	for path in files:
		var target := to.path_join(path)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if DirAccess.copy_absolute(folder.path_join(path), target) != OK:
			return ["cannot write " + target]
		problems.append_array(_write(target + ".import", KEEP))
	var list := describe(folder, files.keys())
	problems.append_array(_write(to.path_join(SoundPack.LIST), _as_text(list)))
	print("pack: %d files, %d of them narration" % [list.size(), list.keys().filter(func(name: String) -> bool: return name.begins_with(Narration.FOLDER)).size()])
	var chosen := SoundPack.read_list(CHOSEN)
	var others := chosen.keys().filter(func(name: String) -> bool: return not list.has(name))
	others.append_array(list.keys().filter(func(name: String) -> bool: return not chosen.has(name) or chosen[name].sha256 != list[name].sha256))
	if not others.is_empty():
		print("pack: %d files are not as scripts/sound_pack.json lists them" % others.size())
	return problems


static func _problems(folder: String, files: Dictionary[String, String]) -> PackedStringArray:
	var result: PackedStringArray = []
	for path in files:
		if not files[path].is_empty():
			result.append("%s: %s" % [path, files[path]])
	if files.is_empty():
		result.append("there is no sound in " + folder)
	return result


static func _as_text(list: Dictionary) -> String:
	return JSON.stringify(list, "\t") + "\n"


static func _write(path: String, text: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ["cannot write " + path]
	file.store_string(text)
	file.close()
	return []


static func _files_in(folder: String, inside: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var here := folder.path_join(inside)
	for file in DirAccess.get_files_at(here):
		result.append(inside.path_join(file))
	for next in DirAccess.get_directories_at(here):
		result.append_array(_files_in(folder, inside.path_join(next)))
	return result
