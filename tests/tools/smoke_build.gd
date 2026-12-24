extends Node
## Runs inside an exported game, added by smoke_build.py as an autoload. Checks
## that every file listed in the smoke/files setting is there and loads, and that
## listing each folder finds exactly the resources it holds in the project.


func _ready() -> void:
	var files: PackedStringArray = ProjectSettings.get_setting("smoke/files")
	var failures := PackedStringArray()
	if not OS.has_feature("template"):
		failures.append("this is not an exported game")

	var folders := {}
	for file in files:
		# The game reads JSON as a plain file.
		if file.get_extension() == "json":
			if JSON.parse_string(FileAccess.get_file_as_string(file)) == null:
				failures.append("cannot read " + file)
		elif load(file) == null:
			failures.append("cannot load " + file)
		folders.get_or_add(file.get_base_dir(), []).append(file.get_file())

	for folder: String in folders:
		var found := []
		for entry in ResourceLoader.list_directory(folder):
			if not entry.ends_with("/"):
				found.append(entry)
		for file: String in folders[folder]:
			if not found.has(file):
				failures.append("%s does not list %s" % [folder, file])
			found.erase(file)
		if not found.is_empty():
			failures.append("%s also lists %s" % [folder, found])

	for failure in failures:
		print("smoke: ", failure)
	print("smoke: checked %d files in %d folders, %d failure(s)" % [files.size(), folders.size(), failures.size()])
	Sound.fall_silent()
	get_tree().quit()
