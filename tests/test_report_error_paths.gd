extends SceneTree
## Call the structured callbacks directly so only synthetic diagnostics enter the report.


func _init() -> void:
	var logger := ReportLog.new()
	logger._log_error(
		"read_map", "/home/FakeFern/private_project/scripts/map.gd", 37,
		"ERR_FILE_NOT_FOUND", "Missing /home/FakeFern/route.json",
		false, Logger.ERROR_TYPE_ERROR, []
	)
	logger._log_error(
		"load_slot", "C:\\Users\\FakeReed\\private_build\\scripts\\slot.gd", 82,
		"Cannot open C:\\Users\\FakeReed\\save.json", "",
		false, Logger.ERROR_TYPE_WARNING, []
	)

	var expected := [
		"ERROR: Missing ~/route.json (map.gd:37 in read_map)",
		"WARNING: Cannot open ~\\save.json (slot.gd:82 in load_slot)",
	]
	if logger.lines() != expected:
		push_error("Report errors and warnings must keep diagnostic details without private paths")
		quit(1)
		return
	quit()
