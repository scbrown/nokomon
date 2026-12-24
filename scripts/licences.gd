extends SceneTree
## Writes the licences of everything in the game that others have made: the engine with
## its parts, and the letters. scripts/public_page.py puts them beside the game.
##
##     godot --headless --path . --script res://scripts/licences.gd -- FILE

const LETTERS := "res://assets/fonts/OFL.txt"


func _init() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(text())
	file.close()
	quit()


static func text() -> String:
	var game: String = ProjectSettings.get_setting("application/config/name")
	var parts: PackedStringArray = [
		"%s is made with Godot Engine and the letters of Galmuri." % game,
		_heading("Godot Engine"), Engine.get_license_text().strip_edges(),
		_heading("Galmuri, changed: only the letters that the game needs, as pictures"),
		FileAccess.get_file_as_string(LETTERS).strip_edges(),
		_heading("Parts of Godot Engine by others"),
	]
	for component in Engine.get_copyright_info():
		var lines: PackedStringArray = [component.name]
		for part: Dictionary in component.parts:
			for owner: String in part.copyright:
				lines.append("  (c) " + owner)
			lines.append("  Licence: " + part.license)
		parts.append("\n".join(lines))
	var licences := Engine.get_license_info()
	for licence: String in licences:
		parts.append_array([_heading("Licence: " + licence), licences[licence].strip_edges()])
	return "\n\n".join(parts) + "\n"


static func _heading(words: String) -> String:
	return "%s\n%s" % [words, "=".repeat(words.length())]
