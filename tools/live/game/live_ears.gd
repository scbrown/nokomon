extends Logger
## Hears the errors of the engine and of scripts. They may come from any thread, at any
## moment, so they are only written down here.
##
## A release build is silent about most mistakes in running code: a call on nothing simply does not
## happen. What it does tell are scripts that do not compile, push_error() and
## everything the engine itself refuses.

const MOST := 40

var _lock := Mutex.new()
var _heard: Array[Dictionary] = []


## All that was heard since the last time.
func take() -> Array[Dictionary]:
	_lock.lock()
	var heard := _heard
	_heard = []
	_lock.unlock()
	return heard


func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var trouble := {"text": code if rationale.is_empty() else rationale, "path": file, "line": line}
	if error_type == ERROR_TYPE_ERROR:
		# Where in the game it came from says more than where in the engine.
		for trace in script_backtraces:
			for frame in trace.get_frame_count():
				if trace.get_frame_file(frame).begins_with("res://"):
					trouble.path = trace.get_frame_file(frame)
					trouble.line = trace.get_frame_line(frame)
					break
	_lock.lock()
	if _heard.size() < MOST:
		_heard.append(trouble)
	_lock.unlock()
