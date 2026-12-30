extends SceneTree
## The lines of steps.txt: seconds count from the start of the report and not from tick zero,
## steps of one tick keep their order, and places read as the report has them. Only the text
## is made here; nothing is replayed.

const Replay := preload("res://tools/replay/replay.gd")
const START_TICK := 7200

var failures := 0


func _init() -> void:
	var report := {
		"start": {"tick": START_TICK},
		"steps": [
			[START_TICK, "press", "move_right"],
			[START_TICK, "click", 1, 320, 180],
			[START_TICK + 60, "release", "move_right"],
			[START_TICK + 60, "touch", 0, 12.5, 48.25],
			[START_TICK + 90, "drag", 0, 13, 47.75],
		],
	}
	var expected: Array[String] = [
		"   +0.00s  press move_right",
		"   +0.00s  click 1 320 180",
		"   +1.00s  release move_right",
		"   +1.00s  touch 0 12.5 48.25",
		"   +1.50s  drag 0 13 47.75",
	]
	_check("a report as the game makes it", report, expected)
	# JSON reads every number as a float; whole ones must still read as whole.
	_check("the same report read from JSON", JSON.parse_string(JSON.stringify(report)), expected)
	print("Replay timeline failures: %d" % failures)
	quit(1 if failures else 0)


func _check(label: String, report: Dictionary, expected: Array[String]) -> void:
	var before := var_to_str(report)
	# replay.gd is a SceneTree of its own; it is made only to ask it for the lines.
	var replay: SceneTree = Replay.new()
	var lines := Array(replay._step_lines(report))
	replay.free()
	if lines != Array(expected):
		failures += 1
		push_error("%s: expected %s Got %s" % [label, expected, lines])
	if var_to_str(report) != before:
		failures += 1
		push_error("%s: the report was changed" % label)
