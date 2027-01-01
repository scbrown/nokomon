extends SceneTree
## The system and the last input of a report: each is taken in every documented value and
## refused for itself, whatever the other says. Imported as JSON only.

## The values the book promises to a tool that writes a report.
const SYSTEMS: Array[String] = ["web", "linux", "windows", "macos", "android", "ios", "freebsd", "other"]
const INPUTS: Array[String] = ["keys", "mouse", "touch", "pad"]

var failures := 0
var checks := 0
var base: Dictionary


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	base = ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})
	_test_known_values()
	_test_refusals()
	print("Report platform and input failures: %d of %d checks" % [failures, checks])
	quit(1 if failures else 0)


func _import(system: Variant, input: Variant) -> Dictionary:
	var report := base.duplicate(true)
	report.game.system = system
	report.window.last_input = input
	# Godot prints an error of its own when it looks for anything but text in a list of
	# text. The refusal is what counts here, so those lines are kept out of the output.
	Engine.print_error_messages = system is String and input is String
	var result := ReportFormat.check(JSON.stringify(report))
	Engine.print_error_messages = true
	return result


func _test_known_values() -> void:
	_expect(ReportFormat.SYSTEMS == SYSTEMS, "the systems are those of the book: %s" % [ReportFormat.SYSTEMS])
	_expect(ReportFormat.INPUTS == INPUTS, "the inputs are those of the book: %s" % [ReportFormat.INPUTS])
	for system in SYSTEMS:
		for input in INPUTS:
			var result := _import(system, input)
			var report: Dictionary = result.get("report", {})
			_expect(
				report.get("game", {}).get("system") == system and report.get("window", {}).get("last_input") == input,
				"%s with %s: %s" % [system, input, result.get("problem", "changed by the import")])


func _test_refusals() -> void:
	var system_problem := {"problem": "The report is refused: its system is not one of %s." % ", ".join(SYSTEMS)}
	var input_problem := {"problem": "The report is refused: its last input is not one of %s." % ", ".join(INPUTS)}
	var wrong_types: Array = [null, true, 0, 1.5, [], {}]
	# A value of the other field is no value of this one.
	var bad_systems: Array = ["", "Linux", "linux ", "beos", "keys"] + wrong_types + [["linux"]]
	var bad_inputs: Array = ["", "Keys", "keys ", "gamepad", "linux"] + wrong_types + [["keys"]]
	for bad: Variant in bad_systems:
		for input in INPUTS:
			var result := _import(bad, input)
			_expect(result == system_problem, "system %s with %s: %s" % [JSON.stringify(bad), input, result.get("problem", "taken")])
	for bad: Variant in bad_inputs:
		for system in SYSTEMS:
			var result := _import(system, bad)
			_expect(result == input_problem, "input %s with %s: %s" % [JSON.stringify(bad), system, result.get("problem", "taken")])


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
