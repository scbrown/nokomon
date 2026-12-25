extends PackChange
## Another sound under the name of one that the game has. Sound asks for it when it plays that one.

const FOLDER := Sound.FOLDER
const ENDINGS: Array[String] = ["wav", "ogg", "mp3", "tres"]

## Name, such as "calls/mossling" -> what is heard.
static var _heard: Dictionary[String, AudioStream] = {}

var _name := ""
var _stream: AudioStream


func read(message: Dictionary, _added: Dictionary[String, StringName]) -> String:
	var path: Variant = message.get("path")
	if not ENDINGS.any(func(ending: String) -> bool: return is_path(path, FOLDER, ending)):
		return "A sound has to be in assets/sound/."
	_name = path.trim_prefix(FOLDER).get_basename()
	key = FOLDER + _name
	if not ResourceLoader.exists(Sound.path_of(_name)):
		return NOT_THERE % ("sound " + _name)
	var bytes := Marshalls.base64_to_raw(message.bytes) if message.get("bytes") is String else PackedByteArray()
	for ending in SoundPack.ENDINGS:
		if _stream == null:
			_stream = SoundPack.decode(bytes, ending)
	if _stream == null:
		return "The sound %s is broken." % _name
	SoundPack.set_loop(_stream, _name.begins_with("places/"))
	return ""


func put() -> bool:
	_heard[_name] = _stream
	Sound.use_others(_heard)
	return true


func take_back() -> void:
	_heard.erase(_name)
	Sound.use_others(_heard)
