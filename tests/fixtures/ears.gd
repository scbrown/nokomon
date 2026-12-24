extends RefCounted
## For tests that play: what Sound has begun since the last forget(). Nobody can listen
## here, but an event that is not heard, or heard as another one, can be found.
##
##     var ears := Ears.new()  # keep it; it stops listening when it is gone
##     ears.forget()
##     ...
##     _expect(ears.heard("world/dog_bark"), "it barks: %s" % [ears.sounds])

var sounds: Array[String] = []


func _init() -> void:
	Sound._node.began.connect(_note)


func heard(sound: String) -> bool:
	return sound in sounds


func forget() -> void:
	sounds.clear()


func _note(sound: String) -> void:
	sounds.append(sound)
	# The game runs faster than the clock here, and what sounds twice in a moment of real
	# time would be heard once.
	Sound._node._last_played.clear()
