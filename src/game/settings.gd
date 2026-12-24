class_name Settings
extends RefCounted
## What the player has set for this device. It belongs to no save, so it is kept in a
## file of its own beside the save. A test or tool that never calls open() keeps nothing.

const FILE := "settings.cfg"
const SECTION := "comfort"
const SHAKING := "shaking_and_flashes"

## The view shakes and creatures brighten when they are hit. Without it every pose,
## number and effect is still there.
static var shaking_and_flashes := not _system_wants_calm()
static var _path := ""


## Read the settings beside this save. Later changes are written there.
static func open(save_path: String) -> void:
	_path = save_path.get_base_dir().path_join(FILE)
	shaking_and_flashes = not _system_wants_calm()
	var file := ConfigFile.new()
	if FileAccess.file_exists(_path) and file.load(_path) == OK:
		var value: Variant = file.get_value(SECTION, SHAKING, shaking_and_flashes)
		if value is bool:
			shaking_and_flashes = value


static func set_shaking_and_flashes(value: bool) -> void:
	shaking_and_flashes = value
	if _path.is_empty():
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, SHAKING, value)
	# If this fails, the choice holds until the game is closed.
	file.save(_path)


## Until the player chooses, the game does what the system asks of every program.
static func _system_wants_calm() -> bool:
	return DisplayServer.accessibility_should_reduce_animation() == 1
