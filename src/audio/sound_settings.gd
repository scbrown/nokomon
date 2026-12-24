class_name SoundSettings
extends RefCounted
## How loud the player wants the game: sounds, places, music and the voice of the story,
## and all of it off.
## Kept in a file of its own, so that it holds for every save and outlives a new game.

const PATH := "user://sound.json"
const SOUNDS := &"sounds"
const PLACES := &"places"
const MUSIC := &"music"
## Only a game with a pack that speaks offers this one, see Sound.has_voice().
const VOICE := &"voice"
## In the order of the menu, with the words there.
const KINDS: Dictionary[StringName, String] = {SOUNDS: "Sounds", PLACES: "Places", MUSIC: "Music", VOICE: "Voice"}
## Steps from silent to full.
const LOUDEST := 5

## Empty keeps nothing: a test or tool never touches the player's file.
var path := ""
var is_off := false
var _steps: Dictionary[StringName, int] = {SOUNDS: LOUDEST, PLACES: LOUDEST, MUSIC: LOUDEST, VOICE: LOUDEST}


## What does not make sense in the file stays at its default.
func read() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	# JSON.parse_string would log an engine error for a damaged file.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	is_off = json.data.get("off") is bool and json.data.off
	for kind in KINDS:
		var value: Variant = json.data.get(String(kind))
		if value is float or value is int:
			_steps[kind] = clampi(int(value), 0, LOUDEST)


## Losing this file is no harm, so a failure is not reported.
func write() -> void:
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	var data := {"off": is_off}
	for kind in KINDS:
		data[String(kind)] = _steps[kind]
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func step(kind: StringName) -> int:
	return _steps[kind]


## One step louder, and after the loudest silent.
func turn(kind: StringName) -> void:
	_steps[kind] = posmod(_steps[kind] + 1, LOUDEST + 1)


## From 0 to 1. The ear hears even steps when the loudness grows with the square.
func volume(kind: StringName) -> float:
	return 0.0 if is_off else pow(float(_steps[kind]) / LOUDEST, 2.0)
