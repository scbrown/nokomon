extends SceneTree
## Where a pointer was in a step of a report: two numbers, with a sign and a fraction if
## they have one. Anything else in their place is refused at that step.

## Every kind of step that ends in a place, after its button or finger.
const KINDS: Array[String] = ["click", "unclick", "touch", "lift", "drag"]
const PAIRS := [[-0.125, 610.25], [1400.5, -0.75], [-16384.75, -2.5], [0.5, 0.0625]]

var failures := 0


func _init() -> void:
	for kind in KINDS:
		_test_round_trip(kind)
		_test_refusals(kind)
	print("Report pointer pairs failures: %d" % failures)
	quit(1 if failures else 0)


## A report whose middle step has `pair` as its place.
func _report(kind: String, pair: Array) -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	return ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "mouse"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"steps": [[1, "press", "ui_accept"], [2, kind, 1] + pair, [3, "release", "ui_accept"]],
		"now": {"save": save.encode()},
	})


## A checked report can be written and checked again without moving the pointer.
func _test_round_trip(kind: String) -> void:
	for pair: Array in PAIRS:
		var text := JSON.stringify(_report(kind, pair))
		for time in 2:
			var result := ReportFormat.check(text)
			var steps: Array = result.get("report", {}).get("steps", [])
			var kept: Array = steps[1].slice(3) if steps.size() == 3 else []
			_expect(kept == pair, "%s at %s after round trip %d: %s %s" % [kind, pair, time + 1, kept, result.get("problem", "")])
			text = JSON.stringify(result.get("report", {}))


func _test_refusals(kind: String) -> void:
	for pair: Array in [[], [-1.5], [-1.5, 2.25, 3.5]]:
		_expect_refusal(kind, pair, "has not the parts a %s has" % kind)
	for pair: Array in [
		[true, 2.25], [-1.5, false], [true, false],
		["-1.5", 2.25], [-1.5, "2.25"], ["-1.5", "2.25"],
	]:
		_expect_refusal(kind, pair, "has no button or finger and place")


## Refused with its one reason and nothing of the report.
func _expect_refusal(kind: String, pair: Array, why: String) -> void:
	var result := ReportFormat.check(JSON.stringify(_report(kind, pair)))
	_expect(result == {"problem": "The report is refused: step 1 %s." % why}, "%s at %s should be refused as '%s', not %s" % [kind, pair, why, result.get("problem", "taken")])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
