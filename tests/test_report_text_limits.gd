extends SceneTree

var failures := 0


func _init() -> void:
	_test_words()
	_test_log()
	print("Report text limit failures: %d" % failures)
	quit(1 if failures else 0)


func _parts() -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	return {
		"id": "a".repeat(32),
		"system": "web",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	}


func _test_words() -> void:
	var parts := _parts()
	var limit := "é".repeat(ReportFormat.MOST_WORDS - 1) + "雨"
	var over := limit + "雪"
	for words: String in [limit, over]:
		parts.words = words
		var report := ReportFormat.make(parts)
		_expect(report.words == limit, "make keeps the first %d letters of %d" % [limit.length(), words.length()])
		var checked := ReportFormat.check(JSON.stringify(report))
		_expect(checked.get("report", {}).get("words") == limit, "round trip from %d letters" % words.length())

	# Bypass make's truncation to exercise the import limit.
	var oversized := ReportFormat.make(parts)
	oversized.words = over
	var refused := ReportFormat.check(JSON.stringify(oversized))
	_expect(not refused.has("report") and "its words" in refused.get("problem", ""), "one extra letter in imported words")


func _test_log() -> void:
	var report := ReportFormat.make(_parts())
	var lines := []
	lines.resize(ReportFormat.MOST_LOG_LINES)
	lines.fill("entry")
	report.log = lines
	var checked := ReportFormat.check(JSON.stringify(report))
	_expect(checked.get("report", {}).get("log") == lines, "exact log line count")
	lines.append("extra")
	_expect_log_refusal(report, "one extra log line")

	var limit := "雨".repeat(ReportFormat.MOST_LOG_LETTERS)
	report.log = [limit]
	checked = ReportFormat.check(JSON.stringify(report))
	_expect(checked.get("report", {}).get("log") == [limit], "exact multibyte log line length")
	report.log[0] = limit + "雪"
	_expect_log_refusal(report, "one extra log letter")
	report.log[0] = 42
	_expect_log_refusal(report, "nonstring log entry")

	report.log[0] = "clean"
	checked = ReportFormat.check(JSON.stringify(report))
	_expect(checked.get("report", {}).get("log") == ["clean"], "clean import after log refusals")


func _expect_log_refusal(report: Dictionary, label: String) -> void:
	var checked := ReportFormat.check(JSON.stringify(report))
	_expect(not checked.has("report") and "its log" in checked.get("problem", ""), label)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
