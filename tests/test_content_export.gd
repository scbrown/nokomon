extends SceneTree
## Exports the web preset's pack to a temporary folder, then starts Godot on
## that pack alone, where every resource is converted and remapped, and checks
## that the catalog still finds everything and that the workbench is not there. Export
## templates are not needed.
##
## The same script is the check inside the pack; NOKOMON_EXPECTED_CONTENT is
## then the content that must be there.

const VARIABLE := "NOKOMON_EXPECTED_CONTENT"


func _init() -> void:
	if OS.has_environment(VARIABLE):
		_check_inside_pack()
	else:
		_export_and_run()


func _export_and_run() -> void:
	var folder := DirAccess.create_temp("nokomon_export_test")
	var pack := folder.get_current_dir().path_join("game.pck")
	var output := []
	var exported := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--export-pack", "Web", pack
	], output, true)
	# In the project they are there, so the check inside the pack can find them.
	var passed := exported == 0 and FileAccess.file_exists(pack) and "res://workbench/workbench.tscn" in _tools()
	if passed:
		OS.set_environment(VARIABLE, _content())
		passed = OS.execute(OS.get_executable_path(), [
			"--headless", "--main-pack", pack,
			"--script", ProjectSettings.globalize_path(get_script().resource_path),
		], output, true) == 0
	if not passed:
		push_error("FAIL: the exported pack\n" + "\n".join(output))
	print("content export: %d failure(s)" % int(not passed))
	quit(int(not passed))


func _check_inside_pack() -> void:
	var expected := OS.get_environment(VARIABLE)
	var remapped := FileAccess.file_exists("res://src/data/moves/leaf_flick.tres.remap")
	var move := ContentCatalog.move(&"leaf_flick")
	print("remapped: %s\nexpected: %s\nfound: %s" % [remapped, expected, _content()])
	var tools := _tools()
	print("tools of the maker: %s" % [tools])
	quit(0 if remapped and tools.is_empty() and _content() == expected and move != null and move.power > 0 else 1)


## What belongs to the maker of the game and not into it.
func _tools() -> PackedStringArray:
	var found: PackedStringArray = []
	for folder: String in ["res://workbench/", "res://workbench/pages/", "res://tests/"]:
		for file in ResourceLoader.list_directory(folder):
			found.append(folder + file)
	return found


func _content() -> String:
	var ids: Array[String] = []
	for list: Array in [
		ContentCatalog.adaptations(), ContentCatalog.affinities(), ContentCatalog.creatures(),
		ContentCatalog.creature_traits(), ContentCatalog.items(), ContentCatalog.moves(),
		ContentCatalog.recruitment_conditions(), ContentCatalog.spawns(), ContentCatalog.statuses(),
	]:
		for resource: Resource in list:
			ids.append(String(resource.id))
	# World features are found the same way.
	for file_name in ResourceLoader.list_directory(ExplorationWorld.FEATURES_FOLDER):
		if file_name.ends_with(".gd"):
			var feature: WorldFeature = load(ExplorationWorld.FEATURES_FOLDER + file_name).new()
			ids.append(file_name)
			feature.free()
	ids.sort()
	return ",".join(ids)
