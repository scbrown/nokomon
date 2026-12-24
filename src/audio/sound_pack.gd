class_name SoundPack
extends RefCounted
## Sounds that take the place of the game's own ones, and recordings of the lines in
## Narration. The game is complete without a pack.
##
## A pack is a folder with the names of assets/sound/: calls/mossling.ogg is heard
## instead of calls/mossling.wav, narration/guide/pool.ogg is spoken. It holds as many
## of them as it likes. A .pck file holds the same folder as res://sound_pack/.
## list.json in it, written by scripts/sound_pack.gd, has the length and the fingerprint
## of every file, so that a damaged one is noticed and left out.

## Where a pack is inside the game file, see scripts/build_game.sh.
const INSIDE := "res://sound_pack/"
## The folder or .pck beside a finished game has this name.
const BESIDE := "sound_pack"
## Names a folder or a .pck, for trying a pack without building.
const VARIABLE := "NOKOMON_SOUND_PACK"
const LIST := "list.json"
const ENDINGS: Array[String] = ["ogg", "mp3", "wav"]

var folder := ""
## Name -> {"seconds": ..., "sha256": ...}. Empty for a folder without a list.
var _list := {}
## Name -> its sound, or null when it is missing or damaged.
var _known: Dictionary[String, AudioStream] = {}


## The pack this game comes with, or null.
static func find() -> SoundPack:
	if FileAccess.file_exists(INSIDE + LIST):
		return SoundPack.new(INSIDE)
	if OS.has_feature("web"):
		return null
	var places: PackedStringArray = [OS.get_environment(VARIABLE)]
	# Beside the editor is not beside the game.
	if OS.has_feature("template"):
		var beside := OS.get_executable_path().get_base_dir().path_join(BESIDE)
		places.append_array([beside, beside + ".pck"])
	for place in places:
		var pack := open(place)
		if pack != null:
			return pack
	return null


## A folder or a .pck; null if it is neither.
static func open(place: String) -> SoundPack:
	if place.get_extension() == "pck":
		# It may add files to the game but never replace one.
		if FileAccess.file_exists(place) and ProjectSettings.load_resource_pack(place, false):
			return SoundPack.new(INSIDE)
	elif not place.is_empty() and DirAccess.dir_exists_absolute(place):
		return SoundPack.new(place)
	return null


func _init(from_folder: String) -> void:
	folder = from_folder if from_folder.ends_with("/") else from_folder + "/"
	_list = read_list(folder + LIST)


## What a list says, or nothing if it is missing or makes no sense.
static func read_list(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


## The sound with this name, or null when the pack has none that can be heard.
func sound(name: String) -> AudioStream:
	if not _known.has(name):
		_known[name] = _load(name)
	return _known[name]


## Not needed for now. It is read again when it is asked for again.
func let_go(stream: AudioStream) -> void:
	var name: Variant = _known.find_key(stream)
	if name != null:
		_known.erase(name)


## Where the file with this name is, or "".
func path_of(name: String) -> String:
	for ending in ENDINGS:
		var path := "%s%s.%s" % [folder, name, ending]
		if FileAccess.file_exists(path):
			return path
	return ""


## Whether there is anything for the voice of the story to say.
func has_narration() -> bool:
	return Narration.lines().keys().any(func(line: StringName) -> bool: return not path_of(line).is_empty())


func _load(name: String) -> AudioStream:
	var path := path_of(name)
	if path.is_empty():
		return null
	var stream: AudioStream
	if not _list.has(name) or _is_as_listed(path, _list[name]):
		stream = decode(FileAccess.get_file_as_bytes(path), path.get_extension())
	if stream == null:
		push_warning("%s in the sound pack is damaged and is left out." % name)
		return null
	_set_loop(stream, name.begins_with("places/"))
	return stream


func _is_as_listed(path: String, entry: Variant) -> bool:
	return entry is Dictionary and entry.get("sha256") == FileAccess.get_sha256(path)


## Null if this is no sound. The first bytes are looked at here, because the engine
## reports an error for everything that it cannot read.
static func decode(bytes: PackedByteArray, ending: String) -> AudioStream:
	var stream: AudioStream
	var head := bytes.slice(0, 12)
	match ending:
		"wav":
			if head.size() == 12 and head.slice(0, 4) == "RIFF".to_ascii_buffer() and head.slice(8) == "WAVE".to_ascii_buffer():
				stream = AudioStreamWAV.load_from_buffer(bytes)
		"ogg":
			if head.slice(0, 4) == "OggS".to_ascii_buffer():
				stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		"mp3":
			var has_tags := head.slice(0, 3) == "ID3".to_ascii_buffer()
			if has_tags or head.size() > 1 and head[0] == 0xff and head[1] & 0xe0 == 0xe0:
				stream = AudioStreamMP3.load_from_buffer(bytes)
	return stream if stream != null and stream.get_length() > 0.0 else null


## Places go on for as long as the player is there, and nothing else does.
static func _set_loop(stream: AudioStream, loops: bool) -> void:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if loops else AudioStreamWAV.LOOP_DISABLED
		if loops and stream.loop_end == 0:
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	else:
		stream.loop = loops
