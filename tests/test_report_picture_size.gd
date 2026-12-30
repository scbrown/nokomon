extends SceneTree
## Three decoded sizes fit the same number of base64 characters.

const LIMIT := 1048576
const REFUSAL := {"problem": "The report is refused: its picture is larger than 1048576 bytes."}

var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var report := ReportFormat.make({
		"id": "a".repeat(32),
		"words": "Private fixture text",
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})
	_expect(ReportFormat.check(JSON.stringify(report)).has("report"), "empty picture")
	var small := Image.create(1, 1, false, Image.FORMAT_RGBA8).save_png_to_buffer()
	report.picture = Marshalls.raw_to_base64(small)
	_expect(ReportFormat.check(JSON.stringify(report)).has("report"), "small PNG")

	# Only the signature and 1x1 IHDR are needed. Never load the padded header as an image.
	var bytes := small.slice(0, 33)
	bytes.resize(LIMIT)
	report.picture = Marshalls.raw_to_base64(bytes)
	var length: int = report.picture.length()
	_expect(ReportFormat.check(JSON.stringify(report)).has("report"), "exact byte limit")
	for extra in [1, 2]:
		bytes.append(0)
		report.picture = Marshalls.raw_to_base64(bytes)
		_expect(report.picture.length() == length, "same encoded length at +%d" % extra)
		# The refusal must contain only the size diagnostic, even for a private report.
		_expect(ReportFormat.check(JSON.stringify(report)) == REFUSAL, "byte refusal at +%d" % extra)

	bytes[0] = 0
	report.picture = Marshalls.raw_to_base64(bytes)
	_expect(ReportFormat.check(JSON.stringify(report)) == REFUSAL, "byte check before PNG parsing")
	print("Report picture size failures: %d" % failures)
	quit(1 if failures else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
