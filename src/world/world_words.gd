class_name WorldWords
extends Label
## A line that stands on the world for a moment: what somebody does, or what helps now.

const SECONDS := 2.5
const LINE_HEIGHT := 36.0
## Below somebody who stands at the place, clear of whatever they look at, or over their
## head where the view ends or the line at its lower edge would cover the words.
const BELOW := 66.0
const EDGE := 105.0

## Always over the head, where what they look at lies below them.
var stays_above := false
var above := -126.0
var _left := 0.0
var _at := Vector2.ZERO


func _init() -> void:
	label_settings = WorldArt.SIGN_LETTERS
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_index = 4
	hide()


## Call this in every step while the player may walk.
func pass_time(delta: float) -> void:
	_left -= delta
	visible = _left > 0.0
	if visible:
		# The view may have moved on, and they stay inside it.
		_place()


## Saying the same again only keeps it there.
func say(line: String, place: Vector2, seconds := SECONDS) -> void:
	text = line
	var has_room := not stays_above and place.y + BELOW < WorldArt.view_of(self).end.y - EDGE
	_at = place + Vector2(0, BELOW if has_room else above)
	if not has_room:
		# In a narrow window there are more lines, and they grow upwards.
		_at.y -= maxf(0.0, WorldArt.words_place(line, _at, WorldArt.view_of(self)).size.y - LINE_HEIGHT)
	_place()
	_left = seconds
	show()


func _place() -> void:
	WorldArt.place_words(self, _at)


func be_quiet() -> void:
	_left = 0.0
	hide()
