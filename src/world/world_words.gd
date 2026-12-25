class_name WorldWords
extends Label
## A line that stands on the world: what somebody does, or what helps now. It stays inside
## the view, in more lines if it has to, and clear of whatever lies over the world: the
## buttons for fingers, the line with the keys and the notice.
##
## Several features may have something to say at once. Whoever has begun first keeps their
## place, and a later line takes the nearest free one. In a window without room for all of
## them the newest one stands, and the others wait and come back: no line is lost. While
## somebody talks they all wait.

## Everything that lies over the world and that no words may stand under.
const COVERS := &"covers_the_world"
## Everybody who has something to say now, also whoever has to wait with it.
const SAYING := &"says_something"
const SECONDS := 2.5
const LINE_HEIGHT := 36.0
## Below somebody who stands at the place, clear of whatever they look at, or over their
## head where the view ends or the line at its lower edge would cover the words.
const BELOW := 66.0
const EDGE := 105.0
## No wider than this, nor than the view without its edges.
const WIDEST := 900.0
const MARGIN := 24.0
## Between the words and a button.
const GAP := 9.0
## Words that have to go aside are not squeezed into less than this.
const NARROWEST := 280.0
## Words that have to move go so much further rather than stand on somebody.
const OVER_SOMEBODY := 300.0
## The mark or the sign over somebody's head.
const SIGNS := 45.0
## Between two lines of different features, so that they do not read as one.
const APART := 12.0
## What was read almost to its end does not come back for so short a time.
const SOON := 1.0

## Always over the head, where what they look at lies below them.
var stays_above := false
var above := -126.0
## A part of the world that they must not cover now, such as the way to go.
var clear_of := Rect2()
## How long it still has to stand there. INF until somebody says otherwise.
var _left := 0.0
## Who has begun before whom.
var _turn := 0
## The name of what tell() has said last, if it is a line of Narration.
var _line := &""
var _at := Vector2.ZERO
var _place := Rect2()

static var _turns := 0
## What all the places depend on, as it was when they were last chosen.
static var _cause := []


func _init() -> void:
	label_settings = WorldArt.SIGN_LETTERS
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z_index = 4
	hide()


## Call this in every step while the player may walk.
func pass_time(delta: float) -> void:
	if not is_saying():
		return
	# Nobody could read it while it had to wait, unless it was almost over.
	if visible or _left <= SOON:
		_left = maxf(_left - delta, minf(_left, SOON) if _is_spoken() else 0.0)
	if is_saying():
		# The view may have moved on, and they stay inside it.
		_arrange()
	else:
		be_quiet()


## Like say(), for a moment that the storyteller may speak of, see Narration. The words stay for
## as long as the voice does.
func tell(line: String, place: Vector2, seconds := SECONDS) -> void:
	say(line, place, seconds)
	_line = Narration.name_of(line)
	# Whatever else is spoken now goes on, if nobody can speak this.
	if not _line.is_empty():
		Sound.speak(_line)


## The words are gone, or something covers them.
func hush() -> void:
	if _is_spoken():
		Sound.stop_speaking()
	_line = &""


func _is_spoken() -> bool:
	return not _line.is_empty() and Sound.spoken_line() == _line


## Saying the same again only keeps it there.
func say(line: String, place: Vector2, seconds := SECONDS) -> void:
	if line != text:
		hush()
	text = line
	var view := WorldArt.view_of(self)
	var has_room := not stays_above and place.y + BELOW < view.end.y - EDGE
	var at := place + Vector2(0, BELOW if has_room else above)
	if not has_room:
		# In a narrow window there are more lines, and they grow upwards.
		at.y -= maxf(0.0, _plain(at, view).size.y - LINE_HEIGHT)
	keep(line, at, seconds)


## The line stands with its upper middle here in the world, or as near to it as there is
## room, until the next call. Call it in every step in which the view may move; an empty
## line is none. With `seconds` it is over by itself, see pass_time().
func keep(line: String, at: Vector2, seconds := INF) -> void:
	text = line
	if line.is_empty():
		be_quiet()
		return
	if not is_saying():
		_turns += 1
		_turn = _turns
		add_to_group(SAYING)
	_at = at
	_left = seconds
	_arrange()


## Also true while they have to wait, and nobody sees them.
func is_saying() -> bool:
	return _left > 0.0


## They are about something that is over now.
func end_soon() -> void:
	_left = minf(_left, SOON)


func be_quiet() -> void:
	hush()
	_left = 0.0
	if is_in_group(SAYING):
		remove_from_group(SAYING)
		_cause = []
	hide()


## Somebody begins to talk, and often about the same.
func let_talk() -> void:
	_cause = []
	if _left <= SOON:
		be_quiet()
	hide()


## Gives everybody who has something to say a place, or lets them wait.
func _arrange() -> void:
	if get_tree().get_first_node_in_group(DialogueBox.TALKING) != null:
		let_talk()
		return
	var saying: Array[WorldWords] = []
	saying.assign(get_tree().get_nodes_in_group(SAYING))
	saying.sort_custom(func(one: WorldWords, other: WorldWords) -> bool: return one._turn < other._turn)
	var view := WorldArt.view_of(self)
	var covers := _covers()
	var cause := [view, covers]
	for words in saying:
		cause.append([words.get_instance_id(), words.text, words._at, words.clear_of])
	if cause != _cause:
		_cause = cause
		if not _find_room(saying, view, covers):
			saying.reverse()
			_find_room(saying, view, covers)
	for words in saying:
		words._take_place()


## One after the other. False if somebody has to wait.
static func _find_room(saying: Array[WorldWords], view: Rect2, covers: Array[Rect2]) -> bool:
	var taken: Array[Rect2] = []
	for words in saying:
		words.visible = words._find_place(view, covers, taken)
		if words.visible:
			taken.append(words._place.grow(APART))
	return taken.size() == saying.size()


func _take_place() -> void:
	autowrap_mode = TextServer.AUTOWRAP_WORD
	# Only once it has the new width does it know how many lines there are. Until the next
	# step it may be too high, which nobody sees.
	if size != _place.size:
		size = _place.size
	if global_position != _place.position:
		global_position = _place.position


## What lies over the world now, in the world's own places.
func _covers() -> Array[Rect2]:
	var to_world := get_canvas_transform().affine_inverse()
	var covers: Array[Rect2] = []
	for cover: Control in get_tree().get_nodes_in_group(COVERS):
		if cover.is_visible_in_tree():
			covers.append((to_world * cover.get_global_rect()).grow(GAP))
	return covers


## Between the edges of the view, whatever lies over them there.
func _plain(at: Vector2, view: Rect2) -> Rect2:
	return _between(at, view.position.x + MARGIN, view.end.x - MARGIN)


## In as few lines as go between these two sides, as near to `at` as they allow.
func _between(at: Vector2, left: float, right: float) -> Rect2:
	var room := minf(WIDEST, right - left)
	var needed := label_settings.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, label_settings.font_size).ceil()
	return Rect2(Vector2(roundf(clampf(at.x - needed.x / 2, left, maxf(left, right - needed.x))), at.y), needed)


## The words go up, down or aside, whichever is the shortest way out from under a cover and
## from the words of others, which are in `taken`. False if there is no place like that.
func _find_place(view: Rect2, covers: Array[Rect2], taken: Array[Rect2]) -> bool:
	var plain := _plain(_at, view)
	_place = plain
	# What they are about may be out of sight, and then so are they.
	if not view.grow(-MARGIN).has_point(Vector2(view.get_center().x, _at.y)):
		return not _meets(plain, taken)
	var over := covers + taken
	if clear_of.has_area():
		over.append(clear_of.grow(GAP))
	var inside := view.grow(-GAP)
	if inside.encloses(plain) and not _meets(plain, over):
		return true
	var lefts: Array[float] = [view.position.x + MARGIN]
	var rights: Array[float] = [view.end.x - MARGIN]
	for cover in over:
		lefts.append(cover.end.x)
		rights.append(cover.position.x)
	var bodies := _bodies(view)
	var least := INF
	for left in lefts:
		for right in rights:
			if right - left < NARROWEST:
				continue
			var place := _between(_at, left, right)
			var heights: Array[float] = [_at.y, inside.position.y, inside.end.y - place.size.y]
			for other in over + bodies:
				heights.append_array([other.position.y - place.size.y, other.end.y])
			for height in heights:
				place.position.y = height
				var way := (place.get_center() - plain.get_center()).abs()
				var cost := way.x + way.y
				if cost >= least or not inside.encloses(place) or _meets(place, over):
					continue
				for body in bodies:
					cost += OVER_SOMEBODY if body.intersects(place) else 0.0
				if cost < least:
					least = cost
					_place = place
	# Alone they would rather be covered than lost.
	return least < INF or taken.is_empty()


func _meets(place: Rect2, covers: Array[Rect2]) -> bool:
	return covers.any(func(cover: Rect2) -> bool: return cover.intersects(place))


## Everybody in sight.
func _bodies(view: Rect2) -> Array[Rect2]:
	var bodies: Array[Rect2] = []
	for who: Node2D in get_tree().get_nodes_in_group(SeeThrough.SEEN) + get_tree().get_nodes_in_group(MakingRoom.PEOPLE):
		if who.is_visible_in_tree():
			var body := SeeThrough._body_of(who).grow_side(SIDE_TOP, SIGNS)
			if body.intersects(view):
				bodies.append(body)
	return bodies
