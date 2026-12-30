extends SceneTree
## Feed a private logger directly so no engine output enters the fixture.

var failures := 0


func _init() -> void:
	var logger := ReportLog.new()
	logger._log_message("from /home/FakeFern/map.json to C:\\Users\\FakeReed\\save.json", false)

	# The raw cutoff falls inside the name. Only redacting first leaves room for edge.json.
	var padding := "x".repeat(ReportFormat.MOST_LOG_LETTERS - 12) + " "
	logger._log_message(padding + "/Users/FakeWillow/edge.json extra", false)
	var snapshot := logger.lines()
	var expected := [
		"from ~/map.json to ~\\save.json",
		padding + "~/edge.json",
	]
	_expect(snapshot == expected, "both homes disappear and the boundary filename fits exactly")

	var recent := []
	for index in ReportLog.KEPT + 2:
		var entry := "entry %d /home/FakeMoss/trace.txt" % index
		logger._log_message(entry, false)
		if index >= 2:
			recent.append("entry %d ~/trace.txt" % index)
	_expect(logger.lines() == recent, "only the latest redacted entries remain, oldest first")
	_expect(snapshot == expected, "overflow leaves the earlier snapshot unchanged")
	quit(1 if failures else 0)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
