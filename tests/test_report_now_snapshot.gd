extends SceneTree
## The now of a report, checked on its own: its start stays good, so only the save or the
## battle of the now can be what is refused.

const NO_SAVE := {"problem": "The report is refused: its now has no save."}
const BAD_BATTLE := {"problem": "The report is refused: the battle of its now is not an object."}

var checks := 0
var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var pristine := ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "battle"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode(), "battle": {}},
	})
	_expect_accepted(pristine, "before any change")
	# Empty and zero values too: they are of the wrong type, not missing.
	var wrong := {
		"false": false, "true": true, "zero": 0, "a number": 7,
		"empty text": "", "text": "save", "an empty list": [], "a list": [{}],
	}
	for name: String in wrong:
		_expect_refused(pristine, "save", wrong[name], NO_SAVE, name)
		_expect_refused(pristine, "battle", wrong[name], BAD_BATTLE, name)
	# No battle is written as null, so null is wrong only as the save.
	_expect_refused(pristine, "save", null, NO_SAVE, "null")
	print("Report now snapshot: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Changes `field` of the now in a copy, and nothing else.
func _expect_refused(pristine: Dictionary, field: String, value: Variant, refusal: Dictionary, name: String) -> void:
	var report := pristine.duplicate(true)
	report.now[field] = value
	var result := ReportFormat.check(JSON.stringify(report))
	_expect(result == refusal, "%s as now.%s: %s" % [name, field, result.get("problem", "accepted")])
	_expect_accepted(pristine, "after %s as now.%s" % [name, field])


func _expect_accepted(report: Dictionary, when: String) -> void:
	var text := JSON.stringify(report)
	var result := ReportFormat.check(text)
	_expect(result == {"report": JSON.parse_string(text)}, "the good report is accepted unchanged %s: %s" % [when, result.get("problem", "")])


func _expect(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(what)
