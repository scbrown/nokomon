extends SceneTree
## The link to the workshop, tools/live/, belongs to whoever makes the game. It is added to
## a finished build from outside, and an exported game has nothing of it: no file, no
## setting, no autoload, and no word about it in the code of the game.
##
## Exports the web preset's pack and looks inside it. The same script is the check inside the pack;
## NOKOMON_LIVE_FILES then holds the names that must not be there.

const VARIABLE := "NOKOMON_LIVE_FILES"
const LINK := "res://tools/live/game/"
## The project's own autoloads. The link would be another one.
const AUTOLOADS: Array[String] = ["autoload/PixelViewFit", "autoload/SoundPlayer", "autoload/Reports"]


func _init() -> void:
	if OS.has_environment(VARIABLE):
		_check_inside_pack()
	else:
		_export_and_run()


func _export_and_run() -> void:
	var names: PackedStringArray = []
	for file in DirAccess.get_files_at(LINK):
		if file.ends_with(".gd"):
			names.append(file)
	var problems := _problems(names, "res://src/")
	if not "live_link.gd" in names or not "talk_panel.gd" in names:
		problems.append("the link is not in " + LINK)
	var folder := DirAccess.create_temp("nokomon_live_test")
	var pack := folder.get_current_dir().path_join("game.pck")
	var output := []
	var exported := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--export-pack", "Web", pack
	], output, true)
	if exported != 0 or not FileAccess.file_exists(pack):
		problems.append("the pack was not made")
	else:
		OS.set_environment(VARIABLE, ",".join(names))
		if OS.execute(OS.get_executable_path(), [
			"--headless", "--main-pack", pack,
			"--script", ProjectSettings.globalize_path(get_script().resource_path),
		], output, true) != 0:
			problems.append("the pack has something of the link in it")
	for problem in problems:
		push_error("FAIL: " + problem)
	if not problems.is_empty():
		print("\n".join(output))
	print("live is outside: %d failure(s)" % problems.size())
	quit(mini(problems.size(), 1))


func _check_inside_pack() -> void:
	var problems := _problems(OS.get_environment(VARIABLE).split(",", false), "res://")
	if not ResourceLoader.exists("res://src/main/main.gd"):
		problems.append("this is not the game")
	for folder: String in ["res://tools/", "res://tools/live/", LINK]:
		if DirAccess.dir_exists_absolute(folder):
			problems.append("there is a folder " + folder)
	for problem in problems:
		print("in the pack: " + problem)
	quit(mini(problems.size(), 1))


func _problems(names: PackedStringArray, folder: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	for property in ProjectSettings.get_property_list():
		if property.name.begins_with("live/") or property.name.begins_with("autoload/") and not property.name in AUTOLOADS:
			problems.append("there is a setting " + property.name)
	if ProjectSettings.get_setting("audio/driver/enable_input", false):
		problems.append("the game asks for the microphone")
	var folders: PackedStringArray = [folder]
	while not folders.is_empty():
		var here := folders[-1]
		folders.remove_at(folders.size() - 1)
		for inner in DirAccess.get_directories_at(here):
			folders.append(here.path_join(inner))
		for file in DirAccess.get_files_at(here):
			var is_named := false
			for name in names:
				# A build has it as .gdc and .gd.remap.
				is_named = is_named or file.begins_with(name)
			if is_named:
				problems.append("there is a file " + here.path_join(file))
			elif file.ends_with(".gd") and FileAccess.get_file_as_string(here.path_join(file)).contains("tools/live"):
				problems.append("%s knows of the link" % file)
	return problems
