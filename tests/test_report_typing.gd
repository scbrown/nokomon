extends SceneTree
## A report says that something was typed, never what: a typing step with any part beyond
## its tick and kind is refused, and the refusal does not repeat that part.

const SECRET := "FakeFernSecret"

var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var report := ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})
	_test_marker_is_kept(report)
	_test_typed_text_is_refused(report)
	print("Report typing failures: %d" % failures)
	quit(1 if failures else 0)


## JSON reads every number as a float, so the steps are written as floats here.
func _steps() -> Array:
	return [
		[1.0, "typing"],
		[2.0, "press", "ui_accept"],
		[3.0, "typing"],
		[4.0, "release", "ui_accept"],
		[5.0, "typing"],
	]


func _test_marker_is_kept(report: Dictionary) -> void:
	report.steps = _steps()
	var result := ReportFormat.check(JSON.stringify(report))
	_expect(result.has("report"), "bare typing markers between presses are accepted: %s" % result.get("problem", ""))
	if result.has("report"):
		_expect(result.report.steps == _steps(), "the steps come back unchanged")


func _test_typed_text_is_refused(report: Dictionary) -> void:
	var payloads := {"a string": SECRET, "a dictionary": {"text": SECRET}}
	# The first step, one between presses, and the last.
	for index: int in [0, 2, 4]:
		for name: String in payloads:
			report.steps = _steps()
			report.steps[index].append(payloads[name])
			var text := JSON.stringify(report)
			_expect(text.contains(SECRET), "the fixture carries the typed text")
			var result := ReportFormat.check(text)
			var where := "%s at step %d" % [name, index]
			_expect(not result.has("report"), "%s is refused" % where)
			var problem: String = result.get("problem", "")
			_expect(problem.contains("step %d " % index), "the refusal names the step of %s" % where)
			_expect(not str(result).contains(SECRET), "the refusal does not repeat %s" % where)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
