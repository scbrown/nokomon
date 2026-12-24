class_name SaveStore
extends RefCounted
## Keeps one save file. A save this build cannot use is moved aside, never
## overwritten. Every save that loads is copied first, so when a file is damaged
## the game goes on as it was when it was last opened.
##
## On the web, user:// is browser storage, which Godot syncs after a file
## opened for writing is closed. There are no threads or native-only calls.

const DEFAULT_PATH := "user://save.json"
## Why write() failed. The satchel shows these in one row.
const NOT_SAVED := "The game could not be saved."
const OUTDATED := "Another tab has saved this game. Reload this page to go on from there."

## One for as long as the page is open, see SaveTabs.
static var _this_tab := SaveTabs.new()

var path: String
var tabs := _this_tab
## What to tell the player after load_save() or a failed write; may be empty.
var notice := ""
## Set when an unusable save could not be moved aside: writing would destroy it.
var _blocked := false


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path


## The saved game, or null to start a new one.
func load_save() -> SaveData:
	notice = ""
	_blocked = false
	var source := path
	if not FileAccess.file_exists(source):
		# Where a rename cannot replace a file in one step, a write interrupted
		# at the wrong moment leaves only the finished temporary file.
		source = _temporary_path()
		if not FileAccess.file_exists(source):
			if not _keeps_files():
				notice = "This browser keeps no files here, so your game will be gone when you close the page."
			return null
	var save := SaveData.decode(_read_json(source))
	if save.problem == SaveData.Problem.NONE:
		# Writing here would also store this tab's older copy of the save.
		if tabs.may_save():
			DirAccess.copy_absolute(source, _previous_path())
		return save
	_set_aside(source, save.problem)
	if save.problem == SaveData.Problem.UNREADABLE and not _blocked:
		return _load_previous()
	return null


## The game as it was when it was last opened, or null. It takes the place of the
## damaged save, so that it is found again.
func _load_previous() -> SaveData:
	if not FileAccess.file_exists(_previous_path()):
		return null
	var save := SaveData.decode(_read_json(_previous_path()))
	if save.problem != SaveData.Problem.NONE or DirAccess.copy_absolute(_previous_path(), path) != OK:
		return null
	# Three rows are all the start menu has room for beside its buttons.
	notice = "Your save could not be read. This is the game as you last opened it."
	return save


## Write beside the save, then replace it, so that an interrupted write leaves
## the previous save in place.
func write(save: SaveData) -> bool:
	if _blocked or _is_outdated():
		return false
	var temporary := _temporary_path()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return _write_failed()
	var stored := file.store_string(JSON.stringify(save.encode(), "\t"))
	file.flush()
	stored = stored and file.get_error() == OK
	file.close()
	if not stored or DirAccess.rename_absolute(temporary, path) != OK:
		return _write_failed()
	tabs.note_save()
	return true


## Move the present save out of the way of a new game, and keep it as
## `save.backup-1.json` and so on. False if that failed; then nothing changed.
func keep_backup() -> bool:
	if _is_outdated():
		return false
	var source := path if FileAccess.file_exists(path) else _temporary_path()
	if DirAccess.rename_absolute(source, _beside(_free_number("backup"), "backup")) != OK:
		notice = "Your present game could not be kept, so no new game was started."
		return false
	# An unfinished write, or the copy, would otherwise be taken for the save.
	for leftover: String in [_temporary_path(), _previous_path()]:
		if FileAccess.file_exists(leftover):
			DirAccess.remove_absolute(leftover)
	return true


func _temporary_path() -> String:
	return path + ".tmp"


func _previous_path() -> String:
	return "%s.previous.%s" % [path.get_basename(), path.get_extension()]


## False in a browser that has forbidden or has no room for storage.
func _keeps_files() -> bool:
	return OS.is_userfs_persistent()


## Another tab went on with this game. Saving here would undo that.
func _is_outdated() -> bool:
	if tabs.may_save():
		return false
	notice = OUTDATED
	return true


func _write_failed() -> bool:
	notice = NOT_SAVED
	return false


func _read_json(source: String) -> Variant:
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null:
		return null
	# JSON.parse_string would log an engine error for a damaged file.
	var json := JSON.new()
	return json.data if json.parse(file.get_as_text()) == OK else null


func _set_aside(source: String, problem: SaveData.Problem) -> void:
	var reason := "could not be read"
	if problem == SaveData.Problem.NEWER_VERSION:
		reason = "is from a newer version"
	elif problem == SaveData.Problem.UNKNOWN_ID:
		reason = "has content this version does not know"
	var number := _free_number("aside")
	if DirAccess.rename_absolute(source, _beside(number, "aside")) == OK:
		notice = "Your save %s. It is kept as %s." % [reason, _beside(number, "aside").get_file()]
	else:
		_blocked = true
		notice = "Your save %s, so saving is off to protect it." % reason


## The first number that no file of this kind has yet.
func _free_number(kind: String) -> int:
	var number := 1
	while FileAccess.file_exists(_beside(number, kind)):
		number += 1
	return number


func _beside(number: int, kind: String) -> String:
	return "%s.%s-%d.%s" % [path.get_basename(), kind, number, path.get_extension()]
