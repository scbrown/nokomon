extends SceneTree
## The id and the commit of a report: kept unchanged by JSON and the check, and refused
## when they are not exact lowercase hex, before anything a replay would use is looked at.
## Everything stays in memory: no report is written, opened or replayed.

const ID := "0123456789abcdeffedcba9876543210"
const COMMIT := "0123456789abcdef0123456789abcdef89abcdef"
const ID_REFUSED := {"problem": "The report is refused: its id is not 32 hex digits."}
const COMMIT_REFUSED := {"problem": "The report is refused: its commit is not empty or a full hash."}

var checks := 0
var failures := 0


func _init() -> void:
	for commit: String in ["", COMMIT]:
		_test_kept(commit)
	_test_refused("id", ID, ID_REFUSED)
	_test_refused("commit", COMMIT, COMMIT_REFUSED)
	# Only the commit may be empty.
	_expect_refused("id", "", ID_REFUSED, "empty")
	print("Report identity: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Twice through JSON and the check, as a report that is saved and sent on.
func _test_kept(commit: String) -> void:
	var text := JSON.stringify(_report(commit))
	for pass_number in [1, 2]:
		var checked := ReportFormat.check(text)
		_expect(checked.has("report"), "pass %d with commit '%s' is accepted: %s" % [pass_number, commit, checked.get("problem", "")])
		if not checked.has("report"):
			return
		_expect(is_same(checked.report.id, ID), "pass %d keeps the id: %s" % [pass_number, checked.report.id])
		_expect(is_same(checked.report.game.commit, commit), "pass %d keeps the commit: %s" % [pass_number, checked.report.game.commit])
		text = JSON.stringify(checked.report)


func _test_refused(field: String, good: String, refusal: Dictionary) -> void:
	var bad := {
		"null": null,
		"a number": 12345678,
		"a truth value": true,
		"a list": [good],
		"an object": {"text": good},
		"one letter short": good.left(-1),
		"one letter long": good + "0",
		"all uppercase": good.to_upper(),
		"one uppercase letter": _with_letter(good, "a", "A"),
		"a Cyrillic a": _with_letter(good, "a", "\u0430"),
		"a fullwidth a": _with_letter(good, "a", "\uff41"),
		"a fullwidth 1": _with_letter(good, "1", "\uff11"),
		"an Arabic-Indic 1": _with_letter(good, "1", "\u0661"),
	}
	for name: String in bad:
		_expect_refused(field, bad[name], refusal, name)


## `good` with its first `letter` replaced; the length stays the same.
func _with_letter(good: String, letter: String, other: String) -> String:
	var at := good.find(letter)
	return good.left(at) + other + good.substr(at + 1)


func _expect_refused(field: String, value: Variant, refusal: Dictionary, name: String) -> void:
	# The field alone is enough to refuse a report that is otherwise good.
	var report := _report(COMMIT)
	_set_field(report, field, value)
	var result := ReportFormat.check(JSON.stringify(report))
	_expect(result == refusal, "%s as the %s: %s" % [name, field, result])
	# With a start and steps no replay could use, the field is still what is refused, so the
	# check stops before them.
	report.start = "no start"
	report.steps = "no steps"
	result = ReportFormat.check(JSON.stringify(report))
	_expect(result == refusal, "%s as the %s, before the start and steps: %s" % [name, field, result])


func _set_field(report: Dictionary, field: String, value: Variant) -> void:
	if field == "id":
		report.id = value
	else:
		report.game.commit = value


func _report(commit: String) -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	return ReportFormat.make({
		"id": ID,
		"commit": commit,
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"steps": [[1, "focus", 1]],
		"now": {"save": save.encode()},
	})


func _expect(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(what)
