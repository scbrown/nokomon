class_name ReportFormat
extends RefCounted
## The form of a bug report, as docs/book/src/making/bug-reports.md fixes it, and the
## check of one that comes from outside. The game makes reports with make(); the replay
## tool reads them with check() and nothing else.
##
## A report is data from outside: check() looks at the type and the size of every part it
## uses, and at whether its IDs are known. It never loads a resource, a path or a script
## that a report names.

const FORMAT := "nokomon-report"
const VERSION := 1
## The whole report, with its picture.
const MOST_BYTES := 2 * 1024 * 1024
## The picture alone, before base64.
const MOST_PICTURE_BYTES := 1024 * 1024
const MOST_WORDS := 1000
const MOST_STEPS := 20000
const MOST_LOG_LINES := 200
const MOST_LOG_LETTERS := 500
const LARGEST_WINDOW := 16384
## The picture once unpacked, read from its header before it is: no side beyond the largest
## window, and at most so many pixels, 64 MB at four bytes each.
const MOST_PICTURE_PIXELS := 4096 * 4096
## A tick, 60 a second since the game started: a year of play.
const MOST_TICK := 60 * 60 * 60 * 24 * 365
## The replay presses every tick from the start to the last step: at most a day of play.
const MOST_REPLAY_TICKS := 60 * 60 * 60 * 24
const SYSTEMS: Array[String] = ["web", "linux", "windows", "macos", "android", "ios", "freebsd", "other"]
const INPUTS: Array[String] = ["keys", "mouse", "touch", "pad"]
const SCREENS: Array[String] = [
	"world", "battle", "talk", "satchel", "party", "journal", "progress", "pause", "start", "other",
]
## The kinds of step, and how many parts each has after its tick and kind.
const STEPS: Dictionary[String, int] = {
	"begin": 1, "press": 1, "release": 1, "click": 3, "unclick": 3, "touch": 3, "lift": 3,
	"drag": 3, "size": 2, "pause": 1, "focus": 1, "typing": 0, "battle": 2,
}
const BATTLE_STEPS: Array[String] = ["move", "switch", "offer", "withdraw"]
const BEGINNINGS: Array[String] = ["new_game", "load", "battle", "region"]
const PNG_SIGNATURE: Array[int] = [137, 80, 78, 71, 13, 10, 26, 10]


## A new report id: 32 hex digits, random, made once for each report.
static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


## The system the game runs on, in the words of the form.
static func system() -> String:
	var name := OS.get_name().to_lower()
	return name if name in SYSTEMS else "other"


## A report check() would take, from its parts. `words` is cut to MOST_WORDS letters.
static func make(parts: Dictionary) -> Dictionary:
	return {
		"format": FORMAT,
		"version": VERSION,
		"id": parts.get("id", new_id()),
		"words": String(parts.get("words", "")).left(MOST_WORDS),
		"game": {"commit": parts.get("commit", ""), "system": parts.get("system", system())},
		"window": parts.get("window", {}),
		"place": parts.get("place", {}),
		"start": parts.get("start", {}),
		"steps": parts.get("steps", []),
		"now": parts.get("now", {}),
		"log": parts.get("log", []),
		"picture": parts.get("picture", ""),
	}


## The report in `text` if it can be used, or why not: {"report": Dictionary} or
## {"problem": String}.
static func check(text: String) -> Dictionary:
	if text.to_utf8_buffer().size() > MOST_BYTES:
		return _refused("it is larger than %d bytes" % MOST_BYTES)
	var json := JSON.new()
	if json.parse(text) != OK:
		# Not the engine's own message: that quotes words of the report.
		return _refused("it is not JSON at line %d" % (json.get_error_line() + 1))
	var report: Variant = json.data
	if not report is Dictionary:
		return _refused("it is not one JSON object")
	var problem := _problem_of(report)
	return _refused(problem) if not problem.is_empty() else {"report": report}


static func _refused(why: String) -> Dictionary:
	return {"problem": "The report is refused: " + why + "."}


static func _problem_of(report: Dictionary) -> String:
	if report.get("format") != FORMAT:
		return "its format is not %s" % FORMAT
	var version: Variant = _whole(report.get("version"))
	if version == null:
		return "it has no version"
	if version > VERSION:
		return "it is version %d, and this checkout reads up to version %d" % [version, VERSION]
	var id: Variant = report.get("id")
	if not id is String or not _is_hex(id, 32):
		return "its id is not 32 hex digits"
	var words: Variant = report.get("words")
	if not words is String or words.length() > MOST_WORDS:
		return "its words are not text of at most %d letters" % MOST_WORDS
	for check: Callable in [_game_problem, _window_problem, _place_problem, _start_problem, _steps_problem, _now_problem, _log_problem, _picture_problem]:
		var problem: String = check.call(report)
		if not problem.is_empty():
			return problem
	return ""


static func _game_problem(report: Dictionary) -> String:
	var game: Variant = report.get("game")
	if not game is Dictionary:
		return "it says nothing of the game"
	var commit: Variant = game.get("commit")
	if not commit is String or not (commit.is_empty() or _is_hex(commit, 40)):
		return "its commit is not empty or a full hash"
	if not game.get("system") in SYSTEMS:
		return "its system is not one of %s" % ", ".join(SYSTEMS)
	return ""


static func _window_side(value: Variant) -> bool:
	var length: Variant = _whole(value)
	return length != null and length >= 1 and length <= LARGEST_WINDOW


static func _window_problem(report: Dictionary) -> String:
	var window: Variant = report.get("window")
	if not window is Dictionary:
		return "it says nothing of the window"
	for side in ["width", "height"]:
		if not _window_side(window.get(side)):
			return "its window %s is not a size" % side
	if not window.get("touch") is bool:
		return "it does not say whether the window takes touch"
	if not window.get("last_input") in INPUTS:
		return "its last input is not one of %s" % ", ".join(INPUTS)
	return ""


static func _place_problem(report: Dictionary) -> String:
	var place: Variant = report.get("place")
	if not place is Dictionary:
		return "it says nothing of the place"
	var region: Variant = place.get("region")
	if not region is String or not (region.is_empty() or ContentCatalog.REGIONS.has(StringName(region))):
		return "its region is not known"
	if not _is_point(place.get("position")):
		return "its position is not two numbers"
	if not place.get("screen") in SCREENS:
		return "its screen is not one of %s" % ", ".join(SCREENS)
	return ""


static func _start_problem(report: Dictionary) -> String:
	var start: Variant = report.get("start")
	if not start is Dictionary:
		return "it has no start"
	var save_problem := _save_problem(start.get("save"), "start")
	if not save_problem.is_empty():
		return save_problem
	var tick: Variant = _whole(start.get("tick"))
	if tick == null or tick < 0 or tick > MOST_TICK:
		return "its start has no tick of at most %d" % MOST_TICK
	if not start.get("kind", "load") in BEGINNINGS:
		return "its start is not one of %s" % ", ".join(BEGINNINGS)
	var battle: Variant = start.get("battle")
	if battle != null:
		if not battle is Dictionary:
			return "the battle it began with is not an object"
		var kind: Variant = _whole(battle.get("kind"))
		if kind == null or kind < 0 or kind >= BattleState.Kind.size():
			return "the battle it began with is of no known kind"
		var fighters := SaveData.decode(battle.get("creatures"))
		if fighters.problem != SaveData.Problem.NONE:
			return "the creatures of the battle it began with cannot be read (%s)" % SaveData.Problem.keys()[fighters.problem]
		if fighters.sanctuary.is_empty() or fighters.sanctuary.size() > SaveData.MAX_PARTY_SIZE:
			return "the battle it began with has no opponents, or more than six"
	return ""


static func _save_problem(save: Variant, where: String) -> String:
	if not save is Dictionary:
		return "its %s has no save" % where
	var decoded := SaveData.decode(save)
	if decoded.problem != SaveData.Problem.NONE:
		return "the save of its %s cannot be read (%s)" % [where, SaveData.Problem.keys()[decoded.problem]]
	return ""


static func _steps_problem(report: Dictionary) -> String:
	var steps: Variant = report.get("steps")
	if not steps is Array or steps.size() > MOST_STEPS:
		return "its steps are not a list of at most %d" % MOST_STEPS
	var start_tick: Variant = _whole(report.get("start", {}).get("tick")) if report.get("start") is Dictionary else null
	for index in steps.size():
		var problem := _step_problem(steps[index])
		if problem.is_empty() and start_tick != null and _whole(steps[index][0]) - start_tick > MOST_REPLAY_TICKS:
			problem = "lies more than a day of play after the start"
		if not problem.is_empty():
			return "step %d %s" % [index, problem]
	return ""


static func _step_problem(step: Variant) -> String:
	if not step is Array or step.size() < 2:
		return "is not a tick and a kind"
	var tick: Variant = _whole(step[0])
	if tick == null or tick < 0 or tick > MOST_TICK:
		return "has no tick of at most %d" % MOST_TICK
	var kind: Variant = step[1]
	if not kind is String or not STEPS.has(kind):
		return "is of no known kind"
	if step.size() != 2 + STEPS[kind]:
		return "has not the parts a %s has" % kind
	match kind:
		"press", "release":
			if not step[2] is String or not InputMap.has_action(StringName(step[2])):
				return "presses no known action"
		"begin":
			if not step[2] in BEGINNINGS:
				return "begins nothing known"
		"click", "unclick", "touch", "lift", "drag":
			if _whole(step[2]) == null or not _is_point(step.slice(3)):
				return "has no button or finger and place"
		"size":
			if not _window_side(step[2]) or not _window_side(step[3]):
				return "has a window size outside 1 to %d pixels" % LARGEST_WINDOW
		"pause", "focus":
			if not (step[2] is float or step[2] is int):
				return "is neither on nor off"
		"battle":
			return _battle_step_problem(step[2], step[3])
	return ""


static func _battle_step_problem(what: Variant, which: Variant) -> String:
	if not what in BATTLE_STEPS:
		return "chooses nothing a battle has"
	if what == "move" and (not which is String or ContentCatalog.move(StringName(which)) == null):
		return "uses no known move"
	if what == "switch":
		var index: Variant = _whole(which)
		if index == null or index < 0 or index >= SaveData.MAX_PARTY_SIZE:
			return "switches to nobody in the party"
	return ""


static func _now_problem(report: Dictionary) -> String:
	var now: Variant = report.get("now")
	if not now is Dictionary:
		return "it has no now"
	var save_problem := _save_problem(now.get("save"), "now")
	if not save_problem.is_empty():
		return save_problem
	var battle: Variant = now.get("battle")
	if battle != null and not battle is Dictionary:
		return "the battle of its now is not an object"
	return ""


static func _log_problem(report: Dictionary) -> String:
	var lines: Variant = report.get("log")
	if not lines is Array or lines.size() > MOST_LOG_LINES:
		return "its log is not a list of at most %d lines" % MOST_LOG_LINES
	for line: Variant in lines:
		if not line is String or line.length() > MOST_LOG_LETTERS:
			return "its log has a line that is not text of at most %d letters" % MOST_LOG_LETTERS
	return ""


static func _picture_problem(report: Dictionary) -> String:
	var picture: Variant = report.get("picture")
	if not picture is String:
		return "its picture is not text"
	if picture.is_empty():
		return ""
	# Base64 is four letters for three bytes.
	if picture.length() > (MOST_PICTURE_BYTES + 2) / 3 * 4:
		return "its picture is larger than %d bytes" % MOST_PICTURE_BYTES
	var bytes := Marshalls.base64_to_raw(picture)
	if bytes.size() > MOST_PICTURE_BYTES:
		return "its picture is larger than %d bytes" % MOST_PICTURE_BYTES
	if bytes.size() < PNG_SIGNATURE.size() or Array(bytes.slice(0, PNG_SIGNATURE.size())) != PNG_SIGNATURE:
		return "its picture is not a PNG"
	# The first chunk of a PNG is its header, with the width and the height: read before
	# anything is unpacked.
	if bytes.size() < 24 or bytes.slice(12, 16).get_string_from_ascii() != "IHDR":
		return "its picture has no PNG header"
	var width := _big_endian(bytes, 16)
	var height := _big_endian(bytes, 20)
	if width < 1 or height < 1 or width > LARGEST_WINDOW or height > LARGEST_WINDOW or width * height > MOST_PICTURE_PIXELS:
		return "its picture is %dx%d, larger than %d pixels unpacked" % [width, height, MOST_PICTURE_PIXELS]
	return ""


static func _big_endian(bytes: PackedByteArray, at: int) -> int:
	return (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3]


## Where a battle stands, as a report keeps it and the replay compares it: the HP of
## everybody, who is on the field, and what the battle asks of the player.
static func battle_summary(state: BattleState) -> Dictionary:
	var data := state.to_dict()
	var hp := []
	for side in ["party", "sanctuary"]:
		hp.append(data.creatures[side].map(func(creature: Dictionary) -> int: return creature.hp))
	return {"hp": hp, "active": data.active, "asked": asked_of(state), "result": data.result, "state": data}


## What the battle waits for: an action, a replacement for one who fainted, or nothing
## because it is over.
static func asked_of(state: BattleState) -> String:
	if not state.result().is_empty():
		return "over"
	return "replacement" if state.needs_replacement() else "action"


## The picture of a checked report, or null.
static func picture_of(report: Dictionary) -> Image:
	var text: String = report.get("picture", "")
	if text.is_empty():
		return null
	var image := Image.new()
	return image if image.load_png_from_buffer(Marshalls.base64_to_raw(text)) == OK else null


static func _is_point(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false
	for number: Variant in value:
		if not (number is float or number is int) or not is_finite(float(number)):
			return false
	return true


static func _is_hex(text: String, length: int) -> bool:
	if text.length() != length:
		return false
	for letter in text:
		if not letter in "0123456789abcdef":
			return false
	return true


## The value as an int, or null if it is not an exact whole number.
static func _whole(value: Variant) -> Variant:
	return SaveData._whole_number(value)
