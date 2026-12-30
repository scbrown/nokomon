extends SceneTree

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
	var text := JSON.stringify(report)
	var files := _stored_files()
	_expect(ReportFormat.check(text) == {"report": JSON.parse_string(text)}, "current report unchanged")

	var future := ReportFormat.VERSION + 1
	var newer := "it is version %d, and this checkout reads up to version %d" % [future, ReportFormat.VERSION]
	report.version = future
	_refused(report, newer, "future version")
	report.erase("version")
	_refused(report, "it has no version", "missing version")
	report.version = ReportFormat.VERSION + 0.5
	_refused(report, "it has no version", "fractional version")
	report.version = str(ReportFormat.VERSION)
	_refused(report, "it has no version", "numeric string")

	report.version = ReportFormat.VERSION
	report.format = "another-format"
	_refused(report, "its format is not %s" % ReportFormat.FORMAT, "wrong format")
	report.format = ReportFormat.FORMAT

	# Establish that this save fails decoding before testing which error wins.
	report.start.save = {}
	_refused(report, "the save of its start cannot be read (UNREADABLE)", "malformed save")
	report.version = future
	_refused(report, newer, "future version takes precedence over malformed save")

	_expect(_stored_files() == files, "import created no save or report files")
	print("Report version failures: %d" % failures)
	quit(1 if failures else 0)


func _refused(report: Dictionary, why: String, label: String) -> void:
	var result := ReportFormat.check(JSON.stringify(report))
	_expect(result == {"problem": "The report is refused: " + why + "."}, label)


func _stored_files() -> Array:
	var files := []
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(SaveStore.DEFAULT_PATH.get_file()):
			files.append(name)
	for folder in [ReportSending.FOLDER, ReportSending.WAITING]:
		if DirAccess.dir_exists_absolute(folder):
			files.append(DirAccess.get_files_at(folder))
	return files


func _expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
