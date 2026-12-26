class_name Sound
extends Node
## Plays everything the player hears.
##
##     Sound.play(&"battle/heal")            # a file in assets/sound/, by its name
##     Sound.play_stream(creature.voice)     # one that content names
##     Sound.stay_in(&"fernwood")            # a file in assets/sound/places/, or none
##     Sound.stay_among({&"fernwood": 1.0, &"rain_light": 0.5})  # several, and how loud
##     Sound.play_far(&"world/evening", 0.5) # once, as loud as a place and behind a voice
##     Sound.play_music(&"ending")           # a file in assets/sound/music/, or none
##     Sound.speak(&"narration/guide/pool")  # a line of Narration, or none
##
## Every file is made by scripts/make_sounds.py; path_of() knows its ending. A SoundPack may have others for the
## same names, and the only ones for the lines. This node is an autoload. Nothing in the
## game may be told by sound alone.

## Something begins to sound: its file, such as "battle/heal".
signal began(sound: String)

const FOLDER := "res://assets/sound/"
## What is long, and therefore packed in the repository: .tres and not .wav. Both play
## alike, because Godot's import packs a .wav in the same way.
const PACKED: PackedStringArray = ["places/", "music/"]
## So many sounds at once. One more takes the place of the oldest.
const VOICES := 6
## The same sound twice within this time is heard once.
const ECHO_MSEC := 50
const PLACE_FADE_SECONDS := 1.5
const MUSIC_FADE_SECONDS := 1.0
## All the rest goes down to this while a line is spoken, within so many seconds. A call is
## as loud as the voice and short, so half is enough to leave the words clear.
const BEHIND_VOICE: Dictionary[StringName, float] = {
	SoundSettings.PLACES: 0.35, SoundSettings.MUSIC: 0.35, SoundSettings.SOUNDS: 0.5,
}
const BEHIND_VOICE_SECONDS := 0.4
## A line begins so long after its text is there. Whoever taps on quickly hears no line,
## and not the first sound of each.
const BREATH_SECONDS := 0.25
## A line that is cut short fades for so long, because a browser ends a sound within one
## sample, and that clicks. Shorter than a breath, so two lines are never heard at once.
const CUT_SECONDS := 0.1
## Long enough for the audio thread to let go of what it plays.
const LAST_MIX_MSEC := 150

static var _node: Sound

var settings := SoundSettings.new()
## Null plays the game's own sounds and says nothing.
var _pack: SoundPack
## Name -> what a pack of the player has in its place, see src/packs/. These come before all others.
var _others: Dictionary[String, AudioStream] = {}
## A browser lets nothing sound before the first key, click or touch, and would warn.
var _may_sound := not OS.has_feature("web")
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_played: Dictionary[String, int] = {}
## What is to be heard where the player is, and how loud, from 0 to 1.
var _wanted: Dictionary[StringName, float] = {}
## One player for everything of this that can be heard now. Each fades from as loud as
## it is, so walking to and fro at a border never clicks.
var _places: Dictionary[StringName, AudioStreamPlayer] = {}
var _far := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
## What to play as soon as something may sound.
var _music_name := &""
var _music_fade: Tween
var _voice := AudioStreamPlayer.new()
## The line that is spoken or about to be, or &"". What still fades in _voice is none.
var _line := &""
## Seconds until it begins.
var _breath := 0.0
## The lines that have begun since the voice was last at another place, whether they came to
## their end or not. They are not spoken again before it has been elsewhere.
var _spoken: Dictionary[StringName, bool] = {}
var _spoken_at := &""
## How far the rest has gone down behind the voice, from 0 to 1.
var _behind_voice := 0.0
## The short sounds that were heard, so that each is unpacked only once. Lines, places and
## music are long: whoever plays one lets go of it afterwards.
var _short: Dictionary[AudioStream, bool] = {}
## The control that had the focus last.
var _focused: WeakRef
## The web page, and what it calls when it is hidden or shown. Kept, or it would not call.
var _page: JavaScriptObject
var _on_page_turned: JavaScriptObject


static func play(sound: StringName, pitch := 1.0) -> void:
	play_stream(load(path_of(sound)), pitch)


## Null plays nothing.
static func play_stream(stream: AudioStream, pitch := 1.0) -> void:
	if _node != null and stream != null:
		_node._play(_node._in_pack(stream), name_of(stream), pitch)


## The file of one of the game's own sounds, such as "battle/heal" or "places/town".
static func path_of(sound: String) -> String:
	var is_packed := Array(PACKED).any(func(kind: String) -> bool: return sound.begins_with(kind))
	return "%s%s.%s" % [FOLDER, sound, "tres" if is_packed else "wav"]


## The name of one of the game's own sounds, such as "battle/heal".
static func name_of(stream: AudioStream) -> String:
	return stream.resource_path.trim_prefix(FOLDER).get_basename()


static func stay_in(place: StringName) -> void:
	var alone: Dictionary[StringName, float] = {}
	if not place.is_empty():
		alone[place] = 1.0
	stay_among(alone)


## All that is heard here, such as the forest and the rain in it. Whatever was heard
## before and is not named fades out.
static func stay_among(places: Dictionary[StringName, float]) -> void:
	if _node != null and _node._wanted != places:
		_node._wanted = places.duplicate()
		_node._begin_places()


## Something that belongs to the place and not to what the player does. It has the
## volume of places, and goes down behind a voice like them.
static func play_far(sound: StringName, loud := 1.0) -> void:
	if _node != null and loud > 0.0:
		_node._play_far(sound, loud)


## Once. It ends by itself, or fades when another begins.
static func play_music(music: StringName) -> void:
	if _node != null:
		_node._play_music(music)


## Call this for every text that takes the place of another. The line before it ends,
## and after a breath this one is spoken, if the pack has it and it was not spoken last at
## this place. What is told beside the main story does not end a line that carries the story,
## and is silent instead. &"" is a text without a name.
static func speak(line: StringName) -> void:
	if _node != null:
		_node._speak(line)


## The player has moved on, or the words are not on the screen any more.
static func stop_speaking() -> void:
	if _node != null:
		_node._line = &""


## The line that is spoken now or in a moment, or &"".
static func spoken_line() -> StringName:
	return _node._line if _node != null else &""


## Whether this game comes with other sounds than its own.
static func has_pack() -> bool:
	return _node != null and _node._pack != null


## Whether there is a voice in this game that the player could turn up or down.
static func has_voice() -> bool:
	return _node != null and _node._pack != null and _node._pack.has_narration()


## Null for none. The running game finds its own; this is for tests and tools.
static func use_pack(pack: SoundPack) -> void:
	_node._pack = pack
	_node._line = &""
	_node._spoken.clear()


## What is heard in the place of the sounds with these names, from now on.
static func use_others(others: Dictionary[String, AudioStream]) -> void:
	if _node != null:
		_node._others = others


## Call this right before the game quits. Godot reports whatever still sounds then as
## a leak, and at the end of the tree it is too late to stop it.
static func fall_silent() -> void:
	if _node == null:
		return
	_node._may_sound = false
	_node._line = &""
	for player: AudioStreamPlayer in _node.get_children():
		player.stop()
	OS.delay_msec(LAST_MIX_MSEC)


## The settings that are heard now. Call apply_settings() after a change.
static func current_settings() -> SoundSettings:
	return _node.settings


static func apply_settings() -> void:
	_node._set_volumes()
	_node.settings.write()


func _enter_tree() -> void:
	_node = self
	# Fading goes on whatever the game does.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for kind in SoundSettings.KINDS:
		if AudioServer.get_bus_index(kind) < 0:
			# In Godot 4.7.1 on Web, add_bus() reorders the sample buses,
			# putting Master in the last slot. Growing the count appends in order.
			AudioServer.bus_count += 1
			AudioServer.set_bus_name(AudioServer.bus_count - 1, kind)
	for index in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = SoundSettings.SOUNDS
		_voices.append(voice)
		add_child(voice)
	_far.bus = SoundSettings.PLACES
	add_child(_far)
	_music.bus = SoundSettings.MUSIC
	add_child(_music)
	_voice.bus = SoundSettings.VOICE
	add_child(_voice)
	# A test or tool runs the engine with a script of its own.
	if get_tree().get_script() == null:
		settings.path = SoundSettings.PATH
		settings.read()
		_pack = SoundPack.find()
	_set_volumes()
	BrowserSound.share_copies()
	# This comes before every _input(), where a menu would keep the key to itself.
	get_window().window_input.connect(_on_window_input)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_tree().node_added.connect(_on_node_added)
	if OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("document")
		_on_page_turned = JavaScriptBridge.create_callback(func(_event: Array) -> void: _set_out_of_sight(_page.hidden))
		_page.addEventListener("visibilitychange", _on_page_turned)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		fall_silent()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_line = &""


## Another tab is in front, or the phone is locked. The game stands still then, but a browser
## goes on with every sound that has begun, so all of it is silenced here and now.
func _set_out_of_sight(is_hidden: bool) -> void:
	AudioServer.set_bus_mute(0, is_hidden)
	if is_hidden:
		_line = &""
		_voice.stop()


func _process(delta: float) -> void:
	_go_on_speaking(delta)
	for place: StringName in _places.keys():
		var player := _places[place]
		var wanted: float = _wanted.get(place, 0.0)
		player.volume_linear = move_toward(player.volume_linear, wanted, delta / PLACE_FADE_SECONDS)
		if player.volume_linear == 0.0 and wanted == 0.0:
			_places.erase(place)
			_end(player)
			player.queue_free()
	var behind := 0.0 if _line.is_empty() else 1.0
	if _behind_voice != behind:
		_behind_voice = move_toward(_behind_voice, behind, delta / BEHIND_VOICE_SECONDS)
		_set_volumes()


func _set_volumes() -> void:
	for kind in SoundSettings.KINDS:
		var bus := AudioServer.get_bus_index(kind)
		var volume := settings.volume(kind) * lerpf(1.0, BEHIND_VOICE.get(kind, 1.0), _behind_voice)
		AudioServer.set_bus_mute(bus, volume == 0.0)
		if volume > 0.0:
			AudioServer.set_bus_volume_linear(bus, volume)


func _on_window_input(event: InputEvent) -> void:
	if _may_sound or not event.is_pressed():
		return
	# A browser does not take a gamepad for a sign that somebody is there.
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		_may_sound = true
		_begin_places()
		if not _music_name.is_empty():
			_play_music(_music_name)


## Every button in the game confirms with the same sound, wherever it is.
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_confirm):
		node.pressed.connect(_confirm)


func _confirm() -> void:
	play(&"menu/confirm")


## The player moves between two things that can be chosen. When a menu opens or shows
## other things, the one before is gone or hidden, and nothing sounds.
func _on_focus_changed(control: Control) -> void:
	var before: Control = _focused.get_ref() if _focused != null else null
	_focused = weakref(control)
	if before is BaseButton and control is BaseButton and before != control and before.is_visible_in_tree():
		play(&"menu/choose")


## The pack's sound of the same name, or the game's own one.
func _in_pack(own: AudioStream) -> AudioStream:
	if _others.has(name_of(own)):
		return _others[name_of(own)]
	var other := _pack.sound(name_of(own)) if _pack != null else null
	return other if other != null else own


func _play(stream: AudioStream, sound: String, pitch: float) -> void:
	var now := Time.get_ticks_msec()
	if not _may_sound or now - _last_played.get(sound, -ECHO_MSEC) < ECHO_MSEC:
		return
	_last_played[sound] = now
	_short[stream] = true
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.play()
	began.emit(sound)


func _speak(line: StringName) -> void:
	if line == _line or (not _line.is_empty() and Narration.is_beside(line) and not Narration.is_beside(_line)):
		return
	_line = &""
	if line.is_empty() or _spoken.has(line) or _pack == null or not _may_sound:
		return
	# Without a voice to hear, the other sounds stay as loud as they are.
	if _pack.sound(line) == null or settings.volume(SoundSettings.VOICE) == 0.0:
		return
	_line = line
	_breath = BREATH_SECONDS


## First the line before fades, then the present one begins, and then it comes to its end.
func _go_on_speaking(delta: float) -> void:
	if not _voice.playing:
		_end(_voice)
	var is_waiting := not _line.is_empty() and _breath > 0.0
	if _voice.playing and (is_waiting or _line.is_empty()):
		if _voice.volume_linear == 0.0:
			_end(_voice)
		_voice.volume_linear = move_toward(_voice.volume_linear, 0.0, delta / CUT_SECONDS)
	if not is_waiting:
		if not _voice.playing:
			_line = &""
		return
	_breath -= delta
	if _breath > 0.0 or _voice.playing:
		# After a very slow frame the line before may still be fading.
		_breath = maxf(_breath, 0.001)
		return
	if Narration.place_of(_line) != _spoken_at:
		_spoken_at = Narration.place_of(_line)
		_spoken.clear()
	_spoken[_line] = true
	_voice.stream = _pack.sound(_line)
	_voice.volume_linear = 1.0
	_voice.play()
	began.emit(String(_line))


## Something long is over, and need not stay in memory.
func _end(player: AudioStreamPlayer) -> void:
	player.stop()
	if player.stream == null:
		return
	BrowserSound.let_go(player.stream)
	if _pack != null:
		_pack.let_go(player.stream)
	player.stream = null


func _play_far(sound: StringName, loud: float) -> void:
	if not _may_sound:
		return
	_far.stream = _in_pack(load(path_of(sound)))
	_short[_far.stream] = true
	_far.volume_linear = loud
	_far.play()
	began.emit(String(sound))


## From silence. What still fades from before is turned up again by _process().
func _begin_places() -> void:
	if not _may_sound:
		return
	for place in _wanted:
		if _wanted[place] <= 0.0 or _places.has(place):
			continue
		var player := AudioStreamPlayer.new()
		player.bus = SoundSettings.PLACES
		player.stream = _in_pack(load(path_of("places/%s" % place)))
		player.volume_linear = 0.0
		add_child(player)
		player.play()
		_places[place] = player
		began.emit("places/%s" % place)


func _play_music(music: StringName) -> void:
	_music_name = music
	if _music_fade != null:
		_music_fade.kill()
	if not _may_sound:
		return
	if music.is_empty():
		_music_fade = create_tween()
		_music_fade.tween_property(_music, "volume_linear", 0.0, MUSIC_FADE_SECONDS)
		_music_fade.tween_callback(_end.bind(_music))
		return
	_end(_music)
	_music.stream = _in_pack(load(path_of("music/%s" % music)))
	_music.volume_linear = 1.0
	_music.play()
	began.emit("music/%s" % music)
