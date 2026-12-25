class_name Packs
extends RefCounted
## The packs of the player: which there are, which are on and in which order.
##
## A pack is a file in the folder `packs` beside the save, or beside a finished game. packs.cfg
## beside the save says what is on. Whenever something changes, all packs are taken back and those that
## are on are put into the game again from the first to the last. So a pack leaves nothing behind when it goes.
## Call this only while no world is there: in the start menu.
##
## Nothing here opens a connection, and nothing of a pack is ever run, see PackFile.

const FOLDER := "packs"
const FILE := "packs.cfg"
## After so many frames a start has gone well.
const FRAMES := 2
const SECTION := "packs"
const ENDED_BADLY := "The game did not start well with your packs, so they are all off."

static var _folder := ""
static var _file := ""
## From the first to the last. The last wins.
static var _all: Array[PackFile] = []
## The IDs in the order that the player has chosen, also while nobody has looked for the files.
static var _order: Array = []
## ID -> true
static var _on: Dictionary[String, bool] = {}
## The changes that are in the game now, in the order in which they went in.
static var _put: Array[PackChange] = []
## In this frame the game has drawn with the packs that are on.
static var _started_at := 0
## What to tell the player, once.
static var notice := ""


## Find the packs beside this save, and put into the game those that are on.
static func open(save_path: String) -> void:
	var file := save_path.get_base_dir().path_join(FILE)
	if file == _file:
		return
	_file = file
	_folder = save_path.get_base_dir().path_join(FOLDER)
	_on.clear()
	notice = ""
	var kept := ConfigFile.new()
	var order: Array = []
	if FileAccess.file_exists(_file) and kept.load(_file) == OK:
		order = _names_in(kept, "order")
		for id: String in _names_in(kept, "on"):
			_on[id] = true
		# The mark is taken away once the first picture is there.
		if kept.get_value(SECTION, "starting", false):
			_on.clear()
			notice = ENDED_BADLY
	# Usually there is nothing to do, and then nothing is read either.
	if not _on.is_empty():
		_mark_start()
		_find(order)
		_renew()
	else:
		_take_all_back()
		_all.clear()
		_order = order
	if not notice.is_empty():
		_keep()


static func _names_in(kept: ConfigFile, key: String) -> Array:
	var value: Variant = kept.get_value(SECTION, key, [])
	return value.filter(func(id: Variant) -> bool: return id is String) if value is Array else []


## Look into the folders again: the player may have put a file there.
static func look_again() -> void:
	_find(_order)
	_renew()


static func all() -> Array[PackFile]:
	return _all


static func is_on(pack: PackFile) -> bool:
	return pack.problem.is_empty() and _on.has(pack.id)


static func on() -> Array[PackFile]:
	return _all.filter(is_on)


## Returns why it cannot be on, or "".
static func turn(pack: PackFile, to_on: bool) -> String:
	if to_on and pack.problem.is_empty():
		_on[pack.id] = true
	else:
		_on.erase(pack.id)
	_renew()
	_keep()
	return pack.problem


## One place earlier (-1) or later (1).
static func move(pack: PackFile, step: int) -> void:
	var place := _all.find(pack)
	var next := clampi(place + step, 0, _all.size() - 1)
	_all.remove_at(place)
	_all.insert(next, pack)
	_renew()
	_keep()


## Those that are on and change something that this one changes, too, and come after it or before it.
static func others(pack: PackFile, after: bool) -> Array[PackFile]:
	var place := _all.find(pack)
	var result: Array[PackFile] = []
	for index in _all.size():
		if index == place or (index > place) != after or not is_on(_all[index]):
			continue
		if _all[index].changes.any(func(change: PackChange) -> bool: return pack.changes.any(change.meets)):
			result.append(_all[index])
	return result


## Take a file from the player, and turn it on. A pack with the same ID is replaced. Returns the
## pack: with a problem nothing is kept.
static func add(bytes: PackedByteArray) -> PackFile:
	# Those that are there keep their places.
	if _all.is_empty():
		_find(_order)
	# The game as it is without packs is what every pack is made for.
	_take_all_back()
	var pack := PackFile.read(bytes)
	if pack.problem.is_empty():
		DirAccess.make_dir_recursive_absolute(_folder)
		pack.path = _folder.path_join("%s.%s" % [pack.id, PackFile.ENDING])
		var file := FileAccess.open(pack.path, FileAccess.WRITE)
		if file == null or not file.store_buffer(bytes):
			pack.problem = "It could not be kept."
		else:
			file.close()
			var ids := _all.map(func(other: PackFile) -> String: return other.id)
			if ids.has(pack.id):
				_all[ids.find(pack.id)] = pack
			else:
				_all.append(pack)
			_on[pack.id] = true
	_renew()
	_keep()
	return pack


## The same for a file, which is left where it is.
static func add_file(path: String) -> PackFile:
	var file := FileAccess.open(path, FileAccess.READ)
	var length := file.get_length() if file != null else 0
	if length <= PackFile.MOST_BYTES:
		return add(file.get_buffer(length) if file != null else PackedByteArray())
	var pack := PackFile.new()
	pack.problem = PackFile.TOO_LARGE
	return pack


## The file is gone afterwards.
static func remove(pack: PackFile) -> void:
	_on.erase(pack.id)
	_take_all_back()
	DirAccess.remove_absolute(pack.path)
	_all.erase(pack)
	_renew()
	_keep()


## Whether it lies in the player's own folder, and not in that of the game.
static func can_remove(pack: PackFile) -> bool:
	return pack.path.get_base_dir() == _folder


## The folder for files of the player, as the system knows it.
static func folder() -> String:
	DirAccess.make_dir_recursive_absolute(_folder)
	return ProjectSettings.globalize_path(_folder)


## What a save keeps of them: ID -> name.
static func names_on() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	for pack in on():
		result[pack.id] = pack.name
	return result


static func _find(order: Array) -> void:
	_take_all_back()
	_all.clear()
	var folders: PackedStringArray = [_folder]
	# Beside the editor is not beside the game.
	if OS.has_feature("template") and not OS.has_feature("web"):
		folders.append(OS.get_executable_path().get_base_dir().path_join(FOLDER))
	var seen := {}
	for folder in folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() != PackFile.ENDING:
				continue
			var pack := PackFile.open(folder.path_join(file))
			if pack.problem.is_empty() and seen.has(pack.id):
				pack.problem = "It is there twice."
			elif pack.problem.is_empty():
				seen[pack.id] = true
			_all.append(pack)
	# New ones come last.
	var place := func(pack: PackFile) -> int: return order.find(pack.id) if order.has(pack.id) else order.size()
	var found := _all.duplicate()
	_all.sort_custom(func(left: PackFile, right: PackFile) -> bool:
		return found.find(left) < found.find(right) if place.call(left) == place.call(right) else place.call(left) < place.call(right)
	)


static func _renew() -> void:
	_take_all_back()
	var wanted := on()
	if not wanted.is_empty():
		_mark_start()
	for pack in wanted:
		var begun := _put.size()
		for change in pack.changes:
			if not change.put():
				pack.problem = "The game could not take it over."
				break
			_put.append(change)
		if not pack.problem.is_empty():
			_take_back(begun)
	_forget()


static func _take_all_back() -> void:
	if not _put.is_empty():
		_take_back(0)
		_forget()


static func _take_back(until: int) -> void:
	while _put.size() > until:
		_put.pop_back().take_back()


## What the game has worked out from its pictures and numbers, and keeps.
static func _forget() -> void:
	MovedPicture.forget()
	BattleBackdrop.forget()
	Familiar.forget_pictures()
	AttachmentPoints.forget_pictures()
	Readiness.forget()


static func _keep() -> void:
	if not _all.is_empty():
		_order = _all.filter(func(pack: PackFile) -> bool: return not pack.id.is_empty()).map(func(pack: PackFile) -> String: return pack.id)
	var kept := ConfigFile.new()
	kept.set_value(SECTION, "order", _order)
	kept.set_value(SECTION, "on", _on.keys())
	if Engine.get_process_frames() < _started_at:
		kept.set_value(SECTION, "starting", true)
	# If this fails, the choice holds until the game is closed.
	kept.save(_file)


## Whatever a pack may do that nobody has thought of: if the game ends before it has drawn two
## pictures, it starts without packs the next time.
static func _mark_start() -> void:
	_started_at = Engine.get_process_frames() + FRAMES
	_keep()
	var tree := Engine.get_main_loop() as SceneTree
	while Engine.get_process_frames() < _started_at:
		await tree.process_frame
	_keep()
