extends Node
## Runs inside an exported game, added by smoke_build.py as an autoload. Measures what the
## game sends to the speakers, and prints for how long it has heard the tones of a pack
## made by tone_pack.py.

## Name -> Hz, as in tone_pack.py.
const TONES: Dictionary[String, float] = {"call": 2600.0, "voice": 3100.0}
const LOUD := 0.01

var _spectrum: AudioEffectSpectrumAnalyzerInstance
var _heard: Dictionary[String, float] = {"call": 0.0, "voice": 0.0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus_effect(0, AudioEffectSpectrumAnalyzer.new())
	_spectrum = AudioServer.get_bus_effect_instance(0, 0)


func _process(delta: float) -> void:
	for tone in TONES:
		var strength := _spectrum.get_magnitude_for_frequency_range(TONES[tone] - 60.0, TONES[tone] + 60.0).length()
		if strength < LOUD:
			continue
		var tenths := int(_heard[tone] * 10.0)
		_heard[tone] += delta
		if int(_heard[tone] * 10.0) > tenths:
			print("smoke: heard the tone of the %s for %.1f s" % [tone, _heard[tone]])
