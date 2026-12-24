class_name ScreenSettings
extends RefCounted
## Whether the player wants the whole screen. Kept in a file of its own, like the
## volume, so that it holds for every save and outlives a new game.

const PATH := "user://screen.json"

## Empty keeps nothing: a test or tool never touches the player's file.
var path := ""
var full_screen := false


## Before the player has ever chosen, the size of the screen decides: a window goes
## well on a large one. On one hardly larger than the window, such as a handheld at
## 1280 x 800, it would only leave a bar.
func read(screen: Vector2i, window: Vector2i) -> void:
	full_screen = screen.x < window.x * 1.1 or screen.y < window.y * 1.2
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	# JSON.parse_string would log an engine error for a damaged file.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		if json.data.get("full_screen") is bool:
			full_screen = json.data.full_screen


## Losing this file is no harm, so a failure is not reported.
func write() -> void:
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"full_screen": full_screen}, "\t"))
	file.close()
