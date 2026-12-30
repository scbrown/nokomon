extends SceneTree
## A battle step that switches names a place in the party: a whole number from zero to
## one less than SaveData.MAX_PARTY_SIZE. Every report goes through JSON, as an imported one does.

const LAST_PLACE := SaveData.MAX_PARTY_SIZE - 1

var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var report := ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "battle"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})
	# The neighbours are switches to the first and the last place, so a wrong index in a
	# refusal would point at a step that is right.
	for index in 3:
		for place: int in [0, LAST_PLACE]:
			_check_accepted(report, index, place)
		for place: Variant in [-1, 0.5, LAST_PLACE + 0.5, false, true, "0", str(LAST_PLACE), SaveData.MAX_PARTY_SIZE]:
			_check_refused(report, index, place)
	print("Report switch failures: %d" % failures)
	quit(1 if failures else 0)


## Two valid switches, with one to `place` put in at `index`.
func _steps(index: int, place: Variant) -> Array:
	var steps := [[10, "battle", "switch", 0], [30, "battle", "switch", LAST_PLACE]]
	steps.insert(index, [[5, 20, 40][index], "battle", "switch", place])
	return steps


func _check_accepted(report: Dictionary, index: int, place: int) -> void:
	report.steps = _steps(index, place)
	var text := JSON.stringify(report)
	var result := ReportFormat.check(text)
	# All three steps come back as they were sent, in their order.
	if not result.has("report") or result.report.steps != JSON.parse_string(text).steps:
		failures += 1
		push_error("Step %d should switch to place %d and keep its neighbours. Got %s" % [index, place, result.get("problem", "other steps")])


func _check_refused(report: Dictionary, index: int, place: Variant) -> void:
	report.steps = _steps(index, place)
	var problem := "The report is refused: step %d switches to nobody in the party." % index
	var result := ReportFormat.check(JSON.stringify(report))
	if result != {"problem": problem}:
		failures += 1
		push_error("Place %s: expected %s Got %s" % [JSON.stringify(place), problem, result.get("problem", "an accepted report")])
	# The neighbours are still good without the step that was refused.
	report.steps.remove_at(index)
	var text := JSON.stringify(report)
	result = ReportFormat.check(text)
	if not result.has("report") or result.report.steps != JSON.parse_string(text).steps:
		failures += 1
		push_error("The neighbours of step %d should be accepted without it. Got %s" % [index, result.get("problem", "other steps")])
