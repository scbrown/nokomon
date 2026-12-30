extends SceneTree
## The comparison of a replay names the first difference by the names of the keys and the
## places in the lists, never by the order in which a dictionary was filled. It says which
## side has what, and leaves both sides as they were. Nothing is replayed here.

const Replay := preload("res://tools/replay/replay.gd")
const CLOSE := Replay.NUMBERS_CLOSE

var failures := 0
var checks := 0


func _init() -> void:
	_test_same()
	_test_first_key()
	_test_missing_keys()
	_test_lengths()
	_test_numbers()
	print("replay compare: %d check(s), %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _test_same() -> void:
	_check("equal", _save(), _save(), "", "")


## Two values differ: the key that comes first by name is told, at every depth.
func _test_first_key() -> void:
	var other := _save()
	other.world.day = 9
	other.party[1].species = "brackenewt"
	other.party[1].status = "asleep"
	_check("first key", _save(), other,
		"DIFFERS first at save.party[1].species: report mossling, replay brackenewt",
		"DIFFERS first at save.party[1].species: report brackenewt, replay mossling")


## A key that only one side has, in a dictionary inside a list, on either side.
func _test_missing_keys() -> void:
	var without := _save()
	without.party[1].erase("hp")
	# These come later by name, so they are not the first.
	without.party[1].species = "brackenewt"
	without.world.erase("day")
	_check("missing key", _save(), without,
		"DIFFERS first at save.party[1].hp: only the report has it",
		"DIFFERS first at save.party[1].hp: only the replay has it")

	# Each side lacks a key of the other: still the first by name, not the report's own first.
	var left := _save()
	left.party[0].erase("hp")
	var right := _save()
	right.party[0].erase("species")
	_check("a key missing on each side", left, right,
		"DIFFERS first at save.party[0].hp: only the replay has it",
		"DIFFERS first at save.party[0].hp: only the report has it")

	# A key without a value is not a missing key.
	_check("empty value", {"hat": null}, {},
		"DIFFERS first at save.hat: only the report has it",
		"DIFFERS first at save.hat: only the replay has it")


func _test_lengths() -> void:
	var shorter := _save()
	shorter.party.pop_back()
	shorter.world.day = 9
	_check("length", _save(), shorter,
		"DIFFERS first at save.party: report has 2, replay 1",
		"DIFFERS first at save.party: report has 1, replay 2")

	# What both lists have is compared before their lengths.
	shorter.party[0].erase("hp")
	_check("before the length", _save(), shorter,
		"DIFFERS first at save.party[0].hp: only the report has it",
		"DIFFERS first at save.party[0].hp: only the replay has it")

	_check("empty list", {"moves": [[]]}, {"moves": [["gust"]]},
		"DIFFERS first at save.moves[0]: report has 0, replay 1",
		"DIFFERS first at save.moves[0]: report has 1, replay 0")


func _test_numbers() -> void:
	for sign: float in [-1.0, 1.0]:
		for part: float in [0.5, 1.0]:
			_check("%s of the limit" % (sign * part), _at(0.0), _at(sign * part * CLOSE), "", "")
		for part: float in [1.5, 100.0]:
			var far := sign * part * CLOSE
			_check("%s of the limit" % (sign * part), _at(0.0), _at(far),
				"DIFFERS first at save.places[0].x: report %s, replay %s" % [0.0, far],
				"DIFFERS first at save.places[0].x: report %s, replay %s" % [far, 0.0])
	_check("whole and broken number", _at(3), _at(3.0), "", "")
	_check("whole numbers", _at(3), _at(4),
		"DIFFERS first at save.places[0].x: report 3, replay 4",
		"DIFFERS first at save.places[0].x: report 4, replay 3")

	# A number that is close enough does not hide the difference after it.
	var other := _at(0.5 * CLOSE)
	other.places[0].y = 8
	_check("after a close number", _at(0.0), other,
		"DIFFERS first at save.places[0].y: report 7, replay 8",
		"DIFFERS first at save.places[0].y: report 8, replay 7")


# --- Helpers ---


func _save() -> Dictionary:
	return {
		"world": {"met_porter": true, "day": 2},
		"party": [
			{"species": "ampust", "hp": 12, "status": ""},
			{"species": "mossling", "hp": 9, "status": ""},
		],
		"inventory": [],
	}


func _at(x: Variant) -> Dictionary:
	return {"places": [{"y": 7, "x": x}]}


## Compares both ways round, with the keys of each side as written and turned about.
func _check(label: String, a: Dictionary, b: Dictionary, forward: String, backward: String) -> void:
	for left: Dictionary in [a, _turned(a)]:
		for right: Dictionary in [b, _turned(b)]:
			_expect_difference(label, left, right, forward)
			_expect_difference(label + ", other way round", right, left, backward)


func _expect_difference(label: String, report: Dictionary, replay: Dictionary, expected: String) -> void:
	var before := _written([report, replay])
	var difference := Replay.first_difference(report, replay, "save")
	_expect(difference == expected, "%s: expected '%s', got '%s' for %s" % [label, expected, difference, before])
	_expect(_written([report, replay]) == before, "%s: both sides stay as they were: %s" % [label, before])


## The same value, with the keys of every dictionary in it filled in the other order.
func _turned(value: Variant) -> Variant:
	if value is Array:
		return value.map(_turned)
	if not value is Dictionary:
		return value
	var keys: Array = value.keys()
	keys.reverse()
	var result := {}
	for key: Variant in keys:
		result[key] = _turned(value[key])
	return result


## With the keys in the order they have; == would not see that order.
func _written(value: Variant) -> String:
	return JSON.stringify(value, "", false, true)


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
