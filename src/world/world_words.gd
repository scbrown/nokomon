class_name WorldWords
extends Label
## A line that stands on the world for a moment: what somebody does, or what helps now.

const SECONDS := 2.5
const WIDTH := 900.0
## Below somebody who stands at the place, clear of whatever they look at.
const BELOW := 66.0

var _left := 0.0


func _init() -> void:
	label_settings = WorldArt.SIGN_LETTERS
	size = Vector2(WIDTH, 36)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_index = 4
	hide()


## Call this in every step while the player may walk.
func pass_time(delta: float) -> void:
	_left -= delta
	visible = _left > 0.0


## Saying the same again only keeps it there.
func say(line: String, place: Vector2, seconds := SECONDS) -> void:
	text = line
	position = place + Vector2(-WIDTH / 2, BELOW)
	_left = seconds
	show()


func be_quiet() -> void:
	_left = 0.0
	hide()
