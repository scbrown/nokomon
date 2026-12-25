class_name ReportLog
extends Logger
## The last lines that the engine printed, its errors and warnings among them, for a bug
## report. The engine may call this from any thread, so a mutex guards the lines.

const KEPT := 60

static var _home_pattern: RegEx

var _lines := PackedStringArray()
var _mutex := Mutex.new()


func _log_message(message: String, error: bool) -> void:
	_keep(("ERROR: " if error else "") + message.strip_edges())


func _log_error(
	function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
	error_type: int, _script_backtrace: Array[ScriptBacktrace]
) -> void:
	var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
	var what := rationale if not rationale.is_empty() else code
	_keep("%s: %s (%s:%d in %s)" % [kind, what, file.get_file(), line, function])


## The kept lines, oldest first, each cut to the length a report takes.
func lines() -> Array:
	_mutex.lock()
	var result := Array(_lines)
	_mutex.unlock()
	return result.map(func(line: String) -> String: return _without_folders(line).left(ReportFormat.MOST_LOG_LETTERS))


## Where the game keeps its files, and the home of whoever plays, name nobody in a report: on
## no system, with either slash, whatever the engine prints.
static func _without_folders(line: String) -> String:
	for folder: String in [OS.get_user_data_dir(), OS.get_environment("HOME"), OS.get_environment("USERPROFILE")]:
		if folder.length() > 1:
			line = line.replace(folder, "~").replace(folder.replace("/", "\\"), "~")
	return _homes().sub(line, "~", true)


static func _homes() -> RegEx:
	if _home_pattern == null:
		_home_pattern = RegEx.create_from_string("(?i)(?:\\b[a-z]:)?[\\\\/]+(?:users|home|documents and settings)[\\\\/]+[^\\\\/\\s:]+")
	return _home_pattern


func _keep(line: String) -> void:
	if line.is_empty():
		return
	_mutex.lock()
	_lines.append(line)
	if _lines.size() > KEPT:
		_lines = _lines.slice(_lines.size() - KEPT)
	_mutex.unlock()
