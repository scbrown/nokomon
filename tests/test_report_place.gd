extends SceneTree
## Where a report says the player stood: the region, the position and the screen, each
## refused for itself when it is imported.

## The screens the book promises to a tool that writes a report.
const SCREENS: Array[String] = [
	"world", "battle", "talk", "satchel", "party", "journal", "progress", "pause", "start", "other",
]
const POSITION := [1400.5, -610.25]
const REGION_PROBLEM := "The report is refused: its region is not known."
const POSITION_PROBLEM := "The report is refused: its position is not two numbers."

var failures := 0


func _init() -> void:
	_test_known_places()
	_test_round_trip()
	_test_refusals()
	print("Report place failures: %d" % failures)
	quit(1 if failures else 0)


func _report(place: Dictionary) -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	return ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": place,
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})


func _place(changes: Dictionary = {}) -> Dictionary:
	return {"region": String(ExplorationWorld.REGION_ID), "position": POSITION, "screen": "world"}.merged(changes, true)


func _test_known_places() -> void:
	_expect(ReportFormat.SCREENS == SCREENS, "the screens are those of the book: %s" % [ReportFormat.SCREENS])
	_expect(ExplorationWorld.REGION_ID in ContentCatalog.REGIONS, "the catalog knows the region of the world")
	var regions: Array[String] = [""]
	for region in ContentCatalog.REGIONS:
		regions.append(String(region))
	for region in regions:
		for screen in SCREENS:
			var place := _place({"region": region, "screen": screen})
			var checked := ReportFormat.check(JSON.stringify(_report(place)))
			_expect(checked.get("report", {}).get("place") == place, "region '%s' on screen %s: %s" % [region, screen, checked.get("problem", "")])


## A checked report can be written and checked again without moving the player.
func _test_round_trip() -> void:
	for position: Array in [[0.0, 0.0], POSITION, [-0.125, 16384.75]]:
		var text := JSON.stringify(_report(_place({"position": position})))
		for time in 2:
			var report: Dictionary = ReportFormat.check(text).get("report", {})
			_expect(report.get("place", {}).get("position") == position, "position %s after round trip %d" % [position, time + 1])
			text = JSON.stringify(report)


func _test_refusals() -> void:
	var good := JSON.stringify(_report(_place()))
	var kept: Dictionary = ReportFormat.check(good).get("report", {})
	var before := kept.duplicate(true)
	_expect(not before.is_empty(), "a good report before the refusals")

	for region: Variant in ["nowhere", "Brassleaf_Fernwood", "brassleaf_fernwood ", null, 1]:
		_expect_refusal({"region": region}, REGION_PROBLEM)
	var screen_problem := "The report is refused: its screen is not one of %s." % ", ".join(SCREENS)
	for screen: String in ["", "nowhere", "World", "world "]:
		_expect_refusal({"screen": screen}, screen_problem)
		_expect_refusal({"region": "", "screen": screen}, screen_problem)
	for position: Variant in [
		[], [1.0], [1.0, 2.0, 3.0],
		["1", 2.0], [1.0, "2"], [true, 2.0], [1.0, false], [null, 2.0], [1.0, null], [[1.0], 2.0],
		null, "1,2", {"x": 1.0, "y": 2.0},
	]:
		_expect_refusal({"position": position}, POSITION_PROBLEM)

	_expect(kept == before, "the report taken before is as it was")
	_expect(ReportFormat.check(good) == {"report": before}, "the good report is still taken after the refusals")


## Refused with its one reason and nothing of the report, and the report given is untouched.
func _expect_refusal(changes: Dictionary, problem: String) -> void:
	var report := _report(_place(changes))
	var before := report.duplicate(true)
	var result := ReportFormat.check(JSON.stringify(report))
	_expect(result == {"problem": problem}, "%s should give '%s', not %s" % [changes, problem, result])
	_expect(report == before, "%s: the refused report is as it was" % changes)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
