extends SceneTree
## What the public page says about the work of others.

const Licences := preload("res://scripts/licences.gd")

var failures := 0


func _init() -> void:
	var text := Licences.text()
	for wanted: String in [
		"Godot Engine contributors", "Lee Minseo", "SIL OPEN FONT LICENSE", "The FreeType Project", "Mozilla Public License",
	]:
		_expect(text.containsn(wanted), "it names: " + wanted)
	for licence: String in Engine.get_license_info():
		_expect(("Licence: " + licence) in text, "it has the licence " + licence)
	print("licences: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
