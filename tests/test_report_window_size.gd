extends SceneTree
## Import dimensions as JSON only. Never apply them to a real window.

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
		"steps": [[1, "focus", 1], [2, "size", 800, 600]],
		"now": {"save": save.encode()},
	})
	_check_side(report, "width", 2)
	_check_side(report, "height", 3)
	print("Report window size failures: %d" % failures)
	quit(1 if failures else 0)


func _check_side(report: Dictionary, side: String, slot: int) -> void:
	for value: Variant in [1, ReportFormat.LARGEST_WINDOW, 0, 1.5, true, ReportFormat.LARGEST_WINDOW + 1]:
		var valid: bool = value is int and value in [1, ReportFormat.LARGEST_WINDOW]
		var initial := report.duplicate(true)
		initial.window[side] = value
		_check(initial, "initial %s = %s" % [side, value], "" if valid else "its window %s" % side)

		var resized := report.duplicate(true)
		resized.steps[1][slot] = value
		_check(resized, "resize %s = %s" % [side, value], "" if valid else "step 1 has a window size")


func _check(report: Dictionary, label: String, refusal: String) -> void:
	var result := ReportFormat.check(JSON.stringify(report))
	if refusal.is_empty():
		if result.has("report"):
			return
	elif not result.has("report") and String(result.get("problem", "")).contains(refusal):
		return
	failures += 1
	push_error("%s: %s" % [label, result.get("problem", "unexpectedly accepted")])
