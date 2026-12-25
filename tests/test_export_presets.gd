extends SceneTree
## The web, Linux and Windows builds must hold the same files. What is inside a
## finished build is checked by tests/tools/smoke_build.py.

const PLATFORMS: Dictionary[String, String] = {
	"Web": "Web", "Linux": "Linux", "Windows": "Windows Desktop",
}
const FILTERS: Array[String] = ["export_filter", "include_filter", "exclude_filter"]

var failures := 0


func _init() -> void:
	var presets := ConfigFile.new()
	_expect(presets.load("res://export_presets.cfg") == OK, "the presets can be read")
	var sections := {}
	for section in presets.get_sections():
		if presets.has_section_key(section, "name"):
			sections[presets.get_value(section, "name")] = section

	for preset in PLATFORMS:
		if not sections.has(preset):
			_expect(false, "there is a %s preset" % preset)
			continue
		var section: String = sections[preset]
		var options := section + ".options"
		_expect(presets.get_value(section, "platform") == PLATFORMS[preset], "%s is for its platform" % preset)
		_expect(presets.get_value(section, "export_path").begins_with("build/"), "%s stays out of git" % preset)
		_expect(presets.get_value(section, "include_filter") == "assets/gen/*.json,assets/book/*.json,assets/fonts/OFL.txt,NOTICES.txt,sound_pack/list.json,commit.txt", "%s has the JSON, the licence of the font, the notices, the list of a sound pack and the commit" % preset)
		for folder: String in ["workbench", "tools"]:
			_expect(folder + "/*" in presets.get_value(section, "exclude_filter").split(","), "%s leaves %s out" % [preset, folder])
		for filter in FILTERS:
			_expect(
				presets.get_value(section, filter) == presets.get_value(sections["Web"], filter),
				"%s has the same %s as Web" % [preset, filter]
			)
		if preset == "Web":
			_expect(presets.get_value(options, "variant/thread_support") == false, "Web uses no threads")
		else:
			_expect(presets.get_value(options, "binary_format/architecture") == "x86_64", "%s is x86_64" % preset)

	var project := ConfigFile.new()
	_expect(project.load("res://project.godot") == OK, "the project settings can be read")
	for key: String in ["renderer/rendering_method", "renderer/rendering_method.mobile"]:
		_expect(project.get_value("rendering", key, "") == "gl_compatibility", "%s is the Compatibility renderer" % key)

	print("export presets: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
