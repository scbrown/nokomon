extends SceneTree

const START_TICK := 120
const LAST_TICK := START_TICK + ReportFormat.MOST_REPLAY_TICKS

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
		"start": {"tick": START_TICK, "save": save.encode()},
		"now": {"save": save.encode()},
	})
	_check_limit(report, [])
	_check_limit(report, [[START_TICK + 1, "focus", 0]])
	print("Report replay duration failures: %d" % failures)
	quit(1 if failures else 0)


func _check_limit(report: Dictionary, earlier: Array) -> void:
	var index := earlier.size()
	report.steps = earlier + [[LAST_TICK, "focus", 1]]
	if not ReportFormat.check(JSON.stringify(report)).has("report"):
		failures += 1
		push_error("Step %d should be accepted exactly a day after the start" % index)

	report.steps[index][0] += 1
	var problem := "The report is refused: step %d lies more than a day of play after the start." % index
	var result := ReportFormat.check(JSON.stringify(report))
	if result != {"problem": problem}:
		failures += 1
		push_error("Expected %s Got %s" % [problem, result])
