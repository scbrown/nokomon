class_name Sound
extends Node
## Plays everything the player hears.
##
##     Sound.play(&"battle/heal")            # a file in assets/sound/, by its name
##     Sound.play_stream(creature.voice)     # one that content names
##     Sound.stay_in(&"fernwood")            # a file in assets/sound/places/, or none
##     Sound.play_music(&"ending")           # a file in assets/sound/music/, or none
##
## Every file is made by scripts/make_sounds.py. This node is an autoload. Nothing in
## the game may be told by sound alone.

## Something begins to sound: its file, such as "battle/heal".
signal began(sound: String)

const FOLDER := "res://assets/sound/"
## So many sounds at once. One more takes the place of the oldest.
const VOICES := 6
## The same sound twice within this time is heard once.
const ECHO_MSEC := 50
const PLACE_FADE_SECONDS := 1.5
const MUSIC_FADE_SECONDS := 1.0
## Long enough for the audio thread to let go of what it plays.
const LAST_MIX_MSEC := 150

static var _node: Sound

var settings := SoundSettings.new()
## A browser lets nothing sound before the first key, click or touch, and would warn.
var _may_sound := not OS.has_feature("web")
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_played: Dictionary[AudioStream, int] = {}
## Where the player is, and one player for every place that can be heard now. A place
## fades from as loud as it is, so walking to and fro at a border never clicks.
var _place := &""
var _places: Dictionary[StringName, AudioStreamPlayer] = {}
var _music := AudioStreamPlayer.new()
## What to play as soon as something may sound.
var _music_name := &""
var _music_fade: Tween
## The control that had the focus last.
var _focused: WeakRef


static func play(sound: StringName, pitch := 1.0) -> void:
	play_stream(load("%s%s.wav" % [FOLDER, sound]), pitch)


## Null plays nothing.
static func play_stream(stream: AudioStream, pitch := 1.0) -> void:
	if _node != null and stream != null:
		_node._play(stream, pitch)


static func stay_in(place: StringName) -> void:
	if _node != null:
		_node._stay_in(place)


## Once. It ends by itself, or fades when another begins.
static func play_music(music: StringName) -> void:
	if _node != null:
		_node._play_music(music)


## Call this right before the game quits. Godot reports whatever still sounds then as
## a leak, and at the end of the tree it is too late to stop it.
static func fall_silent() -> void:
	if _node == null:
		return
	_node._may_sound = false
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
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, kind)
	for index in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = SoundSettings.SOUNDS
		_voices.append(voice)
		add_child(voice)
	_music.bus = SoundSettings.MUSIC
	add_child(_music)
	# A test or tool runs the engine with a script of its own.
	if get_tree().get_script() == null:
		settings.path = SoundSettings.PATH
		settings.read()
	_set_volumes()
	# This comes before every _input(), where a menu would keep the key to itself.
	get_window().window_input.connect(_on_window_input)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_tree().node_added.connect(_on_node_added)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		fall_silent()


func _process(delta: float) -> void:
	for place: StringName in _places.keys():
		var player := _places[place]
		var wanted := 1.0 if place == _place else 0.0
		player.volume_linear = move_toward(player.volume_linear, wanted, delta / PLACE_FADE_SECONDS)
		if player.volume_linear == 0.0 and wanted == 0.0:
			_places.erase(place)
			player.queue_free()


func _set_volumes() -> void:
	for kind in SoundSettings.KINDS:
		var bus := AudioServer.get_bus_index(kind)
		var volume := settings.volume(kind)
		AudioServer.set_bus_mute(bus, volume == 0.0)
		if volume > 0.0:
			AudioServer.set_bus_volume_linear(bus, volume)


func _on_window_input(event: InputEvent) -> void:
	if _may_sound or not event.is_pressed():
		return
	# A browser does not take a gamepad for a sign that somebody is there.
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		_may_sound = true
		_begin_place()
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


func _play(stream: AudioStream, pitch: float) -> void:
	var now := Time.get_ticks_msec()
	if not _may_sound or now - _last_played.get(stream, -ECHO_MSEC) < ECHO_MSEC:
		return
	_last_played[stream] = now
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.play()
	_tell(stream)


func _stay_in(place: StringName) -> void:
	if place != _place:
		_place = place
		_begin_place()


## From silence. If it still fades from before, _process() turns it up again.
func _begin_place() -> void:
	if not _may_sound or _place.is_empty() or _places.has(_place):
		return
	var player := AudioStreamPlayer.new()
	player.bus = SoundSettings.PLACES
	player.stream = load("%splaces/%s.wav" % [FOLDER, _place])
	player.volume_linear = 0.0
	add_child(player)
	player.play()
	_places[_place] = player
	_tell(player.stream)


func _play_music(music: StringName) -> void:
	_music_name = music
	if _music_fade != null:
		_music_fade.kill()
	if not _may_sound:
		return
	if music.is_empty():
		_music_fade = create_tween()
		_music_fade.tween_property(_music, "volume_linear", 0.0, MUSIC_FADE_SECONDS)
		_music_fade.tween_callback(_music.stop)
		return
	_music.stream = load("%smusic/%s.wav" % [FOLDER, music])
	_music.volume_linear = 1.0
	_music.play()
	_tell(_music.stream)


func _tell(stream: AudioStream) -> void:
	began.emit(stream.resource_path.trim_prefix(FOLDER).get_basename())
