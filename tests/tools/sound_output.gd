extends Node
## In a disposable checkout, copy tests/tools/sound_output.{gd,tscn} to the root.
## Set run/main_scene to res://sound_output.tscn. Export Web or Linux. Start
## twice with the same storage (click in the browser to enable audio).
## Require zero failures both times and a restart line on the second run.

# Web samples bypass native audio effects. Tap the bus feeding the speakers,
# even when the browser has assigned that role to the wrong bus.
const TAP := """
const output = GodotAudio.buses.find(bus => bus.getSend() === null);
const meter = GodotAudio.ctx.createAnalyser();
output.getOutputNode().connect(meter);
window.soundPeak = () => {
	const samples = new Float32Array(meter.fftSize);
	meter.getFloatTimeDomainData(samples);
	return Math.max(...samples.map(Math.abs));
};
"""

var capture := AudioEffectCapture.new()
var failures := 0


func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(TAP)
		while not JavaScriptBridge.eval("GodotAudio.ctx.state === 'running'"):
			await get_tree().process_frame
	else:
		AudioServer.add_bus_effect(0, capture)

	var settings := Sound.current_settings()
	settings.path = "user://sound_probe.json"
	if FileAccess.file_exists(settings.path):
		settings.read()
		Sound.apply_settings()
		await _check("restart", [SoundSettings.PLACES, SoundSettings.VOICE])
	else:
		print("First run. Restart after the test to verify persistence.")

	var kinds := SoundSettings.KINDS.keys()
	for i in kinds.size():
		await _try([kinds[i]])
		for j in range(i + 1, kinds.size()):
			await _try([kinds[i], kinds[j]])
	settings.is_off = true
	Sound.apply_settings()
	await _check("all off", kinds)
	settings.is_off = false
	_set_levels([SoundSettings.PLACES, SoundSettings.VOICE])
	print("sound output: %d failure(s)" % failures)
	if not OS.has_feature("web"):
		get_tree().quit(1 if failures else 0)


func _try(silent: Array) -> void:
	_set_levels(silent)
	await _check(str(silent), silent)
	_set_levels([])
	await _check("restored", [])


func _set_levels(silent: Array) -> void:
	var settings := Sound.current_settings()
	for kind in SoundSettings.KINDS:
		var wanted := 0 if kind in silent else SoundSettings.LOUDEST
		while settings.step(kind) != wanted:
			settings.turn(kind)
	Sound.apply_settings()


func _check(label: String, silent: Array) -> void:
	var peaks := []
	for kind in SoundSettings.KINDS:
		var player := AudioStreamPlayer.new()
		player.bus = kind
		player.stream = _tone()
		add_child(player)
		player.play()
		await get_tree().create_timer(0.25).timeout
		var peak := 0.0
		if OS.has_feature("web"):
			peak = JavaScriptBridge.eval("window.soundPeak()")
		else:
			capture.clear_buffer()
			# The headless driver can mix in bursts. Never count an empty buffer as silence.
			var deadline := Time.get_ticks_msec() + 2000
			while capture.get_frames_available() < 2048 and Time.get_ticks_msec() < deadline:
				await get_tree().process_frame
			if capture.get_frames_available() == 0:
				push_error("No audio frames captured")
				failures += 1
			for frame in capture.get_buffer(capture.get_frames_available()):
				peak = maxf(peak, frame.abs().x)
		player.stop()
		player.queue_free()
		peaks.append(peak)
		var passed := peak == 0.0 if kind in silent else peak >= 0.01
		if not passed:
			failures += 1
			push_error("%s: %s peak %f" % [label, kind, peak])
	print(label, " ", peaks)


func _tone() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	var data := PackedByteArray()
	for i in 4410:
		data.append(int(20 * sin(TAU * i / 98.0)) & 255)
	wave.data = data
	wave.mix_rate = 44100
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = data.size()
	return wave
