extends SceneTree
## Only the middle step changes. A short or long row must be refused at that step.

const ARGUMENTS := {
	"begin": ["new_game"],
	"press": ["ui_accept"],
	"release": ["ui_accept"],
	"click": [1, 20, 30],
	"unclick": [1, 20, 30],
	"touch": [0, 20, 30],
	"lift": [0, 20, 30],
	"drag": [0, 20, 30],
	"size": [640, 480],
	"pause": [1],
	"focus": [1],
	"typing": [],
	"battle": ["switch", 0],
}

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
	for kind: String in ReportFormat.STEPS:
		if not ARGUMENTS.has(kind):
			_expect(false, "missing arguments fixture for %s" % kind)
			continue
		var args: Array = ARGUMENTS[kind]
		_expect(args.size() == ReportFormat.STEPS[kind], "%s fixture matches the declared count" % kind)
		var step := [2, kind] + args
		report.steps = [[1, "press", "ui_accept"], step, [3, "release", "ui_accept"]]
		var result := ReportFormat.check(JSON.stringify(report))
		_expect(result.has("report"), "%s with its neighbours is accepted: %s" % [kind, result.get("problem", "")])

		# Typing has no arguments, so shortening its row leaves just the tick.
		report.steps[1] = step.slice(0, -1)
		_expect_refused(report, kind + " one part short")
		report.steps[1] = step + [0]
		_expect_refused(report, kind + " one part long")
	print("Report step arity failures: %d" % failures)
	quit(1 if failures else 0)


func _expect_refused(report: Dictionary, description: String) -> void:
	var result := ReportFormat.check(JSON.stringify(report))
	var problem: String = result.get("problem", "")
	_expect(not result.has("report") and problem.contains("step 1 "), "%s should fail at step 1: %s" % [description, problem])


func _expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
