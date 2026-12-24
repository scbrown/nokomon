class_name BrowserSound
extends RefCounted
## Keeps the memory of a browser small. Elsewhere this does nothing.
##
## In a browser Godot 4.7 unpacks a sound as a whole before it is heard, 0.4 MB for each
## second. It never lets go of that again, even when the stream is gone. It also copies it for
## every start and for every round of a loop. A phone closes a page that takes too much.
## The engine has no call for either, so this speaks to the player inside its script. A
## later engine may have neither fault: then nothing here finds what it looks for.

## The copies are never written to, so one is enough for all.
const SHARE := "try { GodotAudio.Sample.prototype.getAudioBuffer = function () { return this._audioBuffer; }; } catch {}"
const LET_GO := "try { GodotAudio.Sample.delete('%d'); } catch {}"


## Once, before the first sound.
static func share_copies() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SHARE)


## Call this when nothing plays the stream any more. It can be played again: then it is unpacked again.
static func let_go(stream: AudioStream) -> void:
	if stream != null and OS.has_feature("web"):
		JavaScriptBridge.eval(LET_GO % stream.get_instance_id())
