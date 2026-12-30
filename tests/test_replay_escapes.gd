extends SceneTree
## What a replay writes of a report's text: letters that steer a terminal become escapes,
## readable text of any script stays, and the report itself is not changed.

const Replay := preload("res://tools/replay/replay.gd")
const READABLE := "Zoë, naïve café — Łódź, Ωμέγα, Привет, 日本語, e\u0301, 🦊"

var failures := 0


func _init() -> void:
	_test_exact_text()
	_test_edges()
	_test_log_lines()
	_test_json()
	print("replay escapes: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_exact_text() -> void:
	_same(Replay.tame(READABLE), READABLE, "readable text stays as it is")
	var steering := "Zoë\u001b[31m café\r\tnaïve\n日本語\u009b2J\u202e🦊\u2066"
	var written := "Zoë\\u001b[31m café\\u000d\\u0009naïve\\u000a日本語\\u009b2J\\u202e🦊\\u2066"
	_same(Replay.tame(steering), written, "only the steering letters become escapes")
	_same(Replay.tame(written), written, "a second pass changes nothing")
	_same(Replay.tame("a\tb\r\nc\u001b", "\n\t"), "a\tb\\u000d\nc\\u001b", "tabs and new lines stay where they are asked for")


## The first and last letter of every range, and the readable neighbours just outside it.
func _test_edges() -> void:
	for code: int in [0x01, 0x1f, 0x7f, 0x80, 0x9f, 0x202a, 0x202e, 0x2066, 0x2069]:
		_same(Replay.tame(String.chr(code)), "\\u%04x" % code, "U+%04X becomes an escape" % code)
	for code: int in [0x20, 0x7e, 0xa0, 0x2029, 0x202f, 0x2065, 0x206a]:
		_same(Replay.tame(String.chr(code)), String.chr(code), "U+%04X stays" % code)


## A log entry stays one line, whatever new lines it holds, and cannot pass for another.
func _test_log_lines() -> void:
	var log := ["café opened", "saved\r\nERROR: forged\u001b[1A", "\tnaïve"]
	var before := log.duplicate()
	var written := "\n".join(log.map(Replay.tame))
	_same(written, "café opened\nsaved\\u000d\\u000aERROR: forged\\u001b[1A\n\\u0009naïve", "every entry is one line")
	_expect(log == before, "the report's log is not changed")


## before.json, now.json and after.json hold the names that the player gave.
func _test_json() -> void:
	var name := "Zoë\u001b[2J\\\u009b31m\r\n\t\"日本語\"\u007f\u202e🦊"
	var state := {"creatures": [{"name": name}], name: 1.5}
	var before := state.duplicate(true)
	var written: String = Replay.tame_json({"name": name})
	_same(written, "{\n\t\"name\": \"Zoë\\u001b[2J\\\\\\u009b31m\\r\\n\\t\\\"日本語\\\"\\u007f\\u202e🦊\"\n}", "a name in JSON is tame, the layout stays")
	_expect(JSON.parse_string(Replay.tame_json(state)) == state, "the JSON reads back the same")
	_expect(state == before, "the state is not changed")


func _same(actual: String, expected: String, message: String) -> void:
	_expect(actual == expected, "%s: %s" % [message, actual.c_escape()])


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
