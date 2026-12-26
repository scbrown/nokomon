extends Node
## Sounds: another file for one of the game's own, the voice of the agent, and the ears for
## what a person says.
##
## A recording is held in memory until it has gone to the workshop, which stands on the own
## computer. It is never written to a file and never given to a service of the browser.

## The recording is done: what it is, and of what kind.
signal recorded(sound: PackedByteArray, kind: String)
## It cannot be done, and why.
signal failed(why: String)
signal listening

const EARS := &"LiveEars"
const VOICE := &"LiveVoice"
## All the rest goes down to this while somebody speaks.
const BEHIND := 0.3
const LONGEST_SECONDS := 60.0
## Whoever only touches the button has said nothing.
const SHORTEST_SECONDS := 0.3
const TOO_SHORT := "Hold the button while you speak."
## Enough for speech.
const RATE := 16000.0

const BROWSER_EARS := """
window.nokomonEars ??= (() => {
	let recorder = null, stream = null, wanted = false, keeps = false;
	const quiet = () => { stream?.getTracks().forEach((track) => track.stop()); stream = null; };
	return {
		start(told) {
			wanted = true;
			if (!navigator.mediaDevices || !window.MediaRecorder) {
				told('failed', 'The browser gives the microphone only to a page with https.', '');
				return;
			}
			navigator.mediaDevices.getUserMedia({audio: true}).then((given) => {
				stream = given;
				if (!wanted) { quiet(); told('failed', 'Hold the button while you speak.', ''); return; }
				const kind = ['audio/webm;codecs=opus', 'audio/ogg;codecs=opus', 'audio/mp4'].find((one) => MediaRecorder.isTypeSupported(one));
				const parts = [];
				recorder = new MediaRecorder(stream, kind ? {mimeType: kind} : {});
				recorder.ondataavailable = (event) => { if (event.data.size) parts.push(event.data); };
				recorder.onstop = () => {
					quiet();
					if (!keeps) return;
					const type = (recorder.mimeType || 'audio/webm').split(';')[0];
					const reader = new FileReader();
					reader.onload = () => told('sound', reader.result.slice(reader.result.indexOf(',') + 1), type);
					reader.readAsDataURL(new Blob(parts, {type}));
				};
				recorder.start();
				told('listening', '', '');
			}).catch(() => told('failed', 'The browser does not allow the microphone.', ''));
		},
		stop(keep) {
			wanted = false;
			keeps = keep;
			if (recorder && recorder.state !== 'inactive') recorder.stop();
		},
	};
})();
"""
## Only a voice that is on the device itself: others send the words away.
const BROWSER_VOICE := """
((words) => {
	if (!window.speechSynthesis) return;
	speechSynthesis.cancel();
	const voice = speechSynthesis.getVoices().find((one) => one.localService && one.lang.startsWith('en'));
	if (!voice || !words) return;
	const line = new SpeechSynthesisUtterance(words);
	line.voice = voice;
	speechSynthesis.speak(line);
})(%s);
"""

var is_listening := false

var _voice := AudioStreamPlayer.new()
var _ear := AudioStreamPlayer.new()
var _record := AudioEffectRecord.new()
var _began := 0
var _is_quiet := false
## Kept, or the browser could not call it.
var _told: JavaScriptObject
var _browser_ears: JavaScriptObject


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: StringName in [VOICE, EARS]:
		if AudioServer.get_bus_index(bus) < 0:
			# Append as in Sound so muted LiveEars cannot become the Web output.
			AudioServer.bus_count += 1
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var ears := AudioServer.get_bus_index(EARS)
	AudioServer.add_bus_effect(ears, _record)
	# Nobody wants to hear themselves.
	AudioServer.set_bus_mute(ears, true)
	_voice.bus = VOICE
	_voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_voice)
	_ear.bus = EARS
	add_child(_ear)


func _process(_delta: float) -> void:
	if is_listening and _seconds() > LONGEST_SECONDS:
		stop_listening(true)
	var is_quiet := is_listening or _voice.playing
	if is_quiet or _is_quiet:
		_is_quiet = is_quiet
		for kind in SoundSettings.KINDS:
			var volume := Sound.current_settings().volume(kind)
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(kind), volume * (BEHIND if is_quiet else 1.0))


## Without a sound, a voice of the browser says the words, or they are only shown.
func speak(words: String, sound: PackedByteArray) -> void:
	be_silent()
	Sound.stop_speaking()
	if not sound.is_empty():
		var stream := _read(sound)
		if stream != null:
			_voice.stream = stream
			_voice.play()
	elif OS.has_feature("web"):
		JavaScriptBridge.eval(BROWSER_VOICE % JSON.stringify(words), true)


## A new sentence of the person ends the one of the agent.
func be_silent() -> void:
	_voice.stop()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.speechSynthesis?.cancel()", true)


## Hears the person until stop_listening().
func listen() -> void:
	be_silent()
	_began = Time.get_ticks_msec()
	if OS.has_feature("web"):
		if _browser_ears == null:
			JavaScriptBridge.eval(BROWSER_EARS, true)
			_browser_ears = JavaScriptBridge.get_interface("nokomonEars")
			_told = JavaScriptBridge.create_callback(_on_browser_told)
		is_listening = true
		_browser_ears.start(_told)
		return
	if not ProjectSettings.get_setting("audio/driver/enable_input", false) or AudioServer.get_input_device_list().is_empty():
		failed.emit("This game has no microphone.")
		return
	is_listening = true
	_ear.stream = AudioStreamMicrophone.new()
	_ear.play()
	_record.set_recording_active(true)
	listening.emit()


func stop_listening(keeps: bool) -> void:
	if not is_listening:
		return
	is_listening = false
	keeps = keeps and _seconds() >= SHORTEST_SECONDS
	if OS.has_feature("web"):
		_browser_ears.stop(keeps)
	else:
		_record.set_recording_active(false)
		_ear.stop()
		_ear.stream = null
		var sound := _record.get_recording()
		if keeps and sound != null:
			recorded.emit(wav(sound), "audio/wav")
	if not keeps:
		failed.emit(TOO_SHORT)


func _seconds() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0


func _on_browser_told(told: Array) -> void:
	match told[0]:
		"listening":
			_began = Time.get_ticks_msec()
			listening.emit()
		"failed":
			is_listening = false
			failed.emit(told[1])
		"sound":
			recorded.emit(Marshalls.base64_to_raw(told[1]), told[2])


## The recording as the bytes of a .wav file: one channel, and no more than speech needs.
static func wav(sound: AudioStreamWAV) -> PackedByteArray:
	var channels := 2 if sound.stereo else 1
	var step := maxi(1, floori(sound.mix_rate / RATE))
	var count := sound.data.size() / (2 * channels * step)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	for index in count:
		var sum := 0
		for part in step * channels:
			sum += sound.data.decode_s16((index * step * channels + part) * 2)
		samples.encode_s16(index * 2, sum / (step * channels))
	var rate := sound.mix_rate / step
	var bytes := "RIFF".to_ascii_buffer()
	bytes.append_array(PackedInt32Array([36 + samples.size()]).to_byte_array())
	bytes.append_array("WAVEfmt ".to_ascii_buffer())
	# Sixteen bytes, plain samples, one channel, two bytes for each.
	bytes.append_array(PackedInt32Array([16, 1 | 1 << 16, rate, rate * 2, 2 | 16 << 16]).to_byte_array())
	bytes.append_array("data".to_ascii_buffer())
	bytes.append_array(PackedInt32Array([samples.size()]).to_byte_array())
	return bytes + samples


static func _read(bytes: PackedByteArray) -> AudioStream:
	match bytes.slice(0, 4).get_string_from_ascii():
		"OggS":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"RIFF":
			return AudioStreamWAV.load_from_buffer(bytes)
	return null


## Another sound under the name of one that is there. It is heard once at the same time.
func replace(path: String, bytes: PackedByteArray) -> Dictionary:
	var link := get_parent()
	var fresh := _read(bytes)
	if fresh == null:
		return link.no("That is neither a .wav nor an .ogg file.")
	var there: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	if there == null:
		return link.no("There is no sound %s." % path)
	if there.get_class() == fresh.get_class():
		# Who holds it, such as a creature its call, has the new one.
		for property in fresh.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE and not property.name in ["resource_path", "script", "loop_mode", "loop_begin", "loop_end"]:
				there.set(property.name, fresh.get(property.name))
		if there is AudioStreamWAV and there.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			there.loop_end = roundi(there.get_length() * there.mix_rate)
		BrowserSound.let_go(there)
	else:
		fresh.take_over_path(path)
		there = fresh
	if not path in link.changed:
		link.changed.append(path)
	Sound.play_stream(there)
	return link.yes()
