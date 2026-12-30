extends SceneTree
## A refused report may hold what somebody wrote. The refusal says which part is wrong and
## repeats nothing of it. The region and the screen have their exact refusals in
## tests/test_report_place.gd.

## Stands for private text. No refusal, field or ID of the game contains it. Letters only:
## the JSON reader ends a bare word at anything else, and would quote just a part of it.
const MARKER := "zqprivatemarker"

var failures := 0
var checks := 0
var good: Dictionary


func _init() -> void:
	good = _report()
	_test_taken()
	_test_fields()
	_test_steps()
	_test_broken_json()
	_test_taken()
	print("Report refusal privacy failures: %d of %d checks" % [failures, checks])
	quit(1 if failures else 0)


func _report() -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var player := save.encode()
	save.sanctuary = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Foe")]
	# The marker is in the words from the start: they are allowed to hold it, a refusal is not.
	return ReportFormat.make({
		"id": "a".repeat(32),
		"words": MARKER,
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "battle"},
		"start": {"tick": 0, "kind": "battle", "save": player, "battle": {"kind": 0, "creatures": save.encode()}},
		"steps": [[1, "press", "ui_accept"], [2, "battle", "switch", 0], [3, "release", "ui_accept"]],
		"now": {"save": player},
	})


func _test_taken() -> void:
	var result := ReportFormat.check(JSON.stringify(good))
	_expect(result.get("report", {}).get("words") == MARKER, "a good report is taken with its words: %s" % result.get("problem", "other words"))
	_expect(result.get("report", {}).get("steps", []).size() == good.steps.size(), "a good report is taken with its steps")


func _test_fields() -> void:
	var fields := {
		"its system ": ["game", "system"],
		"its last input ": ["window", "last_input"],
		"its start ": ["start", "kind"],
		"the battle it began with is of no known kind": ["start", "battle", "kind"],
	}
	for named: String in fields:
		var report := good.duplicate(true)
		var path: Array = fields[named]
		var holder := report
		for part: String in path.slice(0, -1):
			holder = holder[part]
		holder[path.back()] = MARKER
		_expect_private(JSON.stringify(report), named, ".".join(path))


func _test_steps() -> void:
	var steps := {
		"an unknown kind": [2, MARKER],
		"an unknown kind with parts": [2, MARKER, MARKER, MARKER],
		"a kind in a list": [2, [MARKER]],
		"a kind in an object": [2, {MARKER: MARKER}],
		"a part too many": [2, "press", "ui_accept", MARKER],
		"an unknown action": [2, "press", MARKER],
		"an unknown beginning": [2, "begin", MARKER],
		"an unknown battle choice": [2, "battle", MARKER, 0],
		"an unknown move": [2, "battle", "move", MARKER],
	}
	for label: String in steps:
		for index: int in good.steps.size():
			var report := good.duplicate(true)
			report.steps[index] = steps[label]
			_expect_private(JSON.stringify(report), "step %d " % index, "%s at step %d" % [label, index])


## The JSON reader of the engine quotes a word that it does not know.
func _test_broken_json() -> void:
	var text := JSON.stringify(good)
	var quoted := JSON.stringify(MARKER)
	_expect(text.contains(quoted), "the words are in the text")
	_expect_private(text.replace(quoted, MARKER), "it is not JSON at line 1", "words without quotes")
	_expect_private(text.replace(quoted, quoted + MARKER), "it is not JSON at line 1", "words after the closing quote")
	_expect_private("{\n\"words\": %s}" % MARKER, "it is not JSON at line 2", "a word on the second line")


func _expect_private(text: String, named: String, label: String) -> void:
	var result := ReportFormat.check(text)
	var problem: String = result.get("problem", "")
	_expect(not result.has("report") and problem.contains(named), "%s should be refused as '%s': %s" % [label, named, problem])
	_expect(not str(result).to_lower().contains(MARKER), "%s is repeated by its refusal: %s" % [label, problem])


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
