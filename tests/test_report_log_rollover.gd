extends SceneTree
## Exercise the first eviction without registering the logger with the engine.

var failures := 0


func _init() -> void:
	var logger := ReportLog.new()
	for number in range(1, ReportLog.KEPT + 1):
		logger._log_message("  message %d\n" % number, number % 2 == 0)

	var snapshot := logger.lines()
	var full := _expected_from(1)
	_expect(snapshot == full, "at capacity every message remains in order with its error prefix")

	logger._log_message("", false)
	logger._log_message(" \t\n", false)
	_expect(logger.lines() == full, "blank messages do not evict entries")

	var next := ReportLog.KEPT + 1
	logger._log_message("message %d" % next, next % 2 == 0)
	_expect(logger.lines() == _expected_from(2), "the next message evicts only the oldest entry")
	_expect(snapshot == full, "the full snapshot survives rollover unchanged")
	quit(1 if failures else 0)


func _expected_from(first: int) -> Array[String]:
	var expected: Array[String] = []
	for number in range(first, first + ReportLog.KEPT):
		var pattern := "message %d" if number % 2 == 1 else "ERROR: message %d"
		expected.append(pattern % number)
	return expected


func _expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
