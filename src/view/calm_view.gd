class_name CalmView
extends RefCounted
## Whether the player wants less flicker and movement. Whatever flashes, shivers or
## falls asks `CalmView.is_on` and then stays still or changes slowly. Nothing is told
## by the movement alone, so the game can be played the same way.
##
## It is kept in a file of its own beside the save, so it outlives a new game, and a
## test with a temporary save never touches the player's file.

const FILE := "view.json"

static var is_on := false
## Empty keeps nothing.
static var _path := ""


## Read what was chosen before. Without a save nothing is kept.
static func use_beside(store: SaveStore) -> void:
	is_on = false
	_path = "" if store == null else store.path.get_base_dir().path_join(FILE)
	if _path.is_empty() or not FileAccess.file_exists(_path):
		return
	# JSON.parse_string would log an engine error for a damaged file.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) == OK and json.data is Dictionary:
		is_on = json.data.get("calm") == true


## Losing this file is no harm, so a failure is not reported.
static func turn() -> void:
	is_on = not is_on
	if _path.is_empty():
		return
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"calm": is_on}))
		file.close()
