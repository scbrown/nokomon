class_name WorldWords
extends Label
## A line that stands on the world: what somebody does, or what helps now. It stays inside
## the view, in more lines if it has to, and clear of whatever lies over the world: the
## buttons for fingers, the line with the keys and the notice.

## Everything that lies over the world and that no words may stand under.
const COVERS := &"covers_the_world"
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

## Always over the head, where what they look at lies below them.
var stays_above := false
var above := -126.0
## A part of the world that they must not cover now, such as the way to go.
var clear_of := Rect2()
var _left := 0.0
var _at := Vector2.ZERO
## What the place depends on, as it was when it was last chosen.
var _cause := []
var _place := Rect2()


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
		stand_at(_at)


## Saying the same again only keeps it there.
func say(line: String, place: Vector2, seconds := SECONDS) -> void:
	text = line
	var view := WorldArt.view_of(self)
	var has_room := not stays_above and place.y + BELOW < view.end.y - EDGE
	_at = place + Vector2(0, BELOW if has_room else above)
	if not has_room:
		# In a narrow window there are more lines, and they grow upwards.
		_at.y -= maxf(0.0, _plain(_at, view).size.y - LINE_HEIGHT)
	stand_at(_at)
	_left = seconds
	show()


## They are about something that is over now.
func end_soon() -> void:
	_left = minf(_left, 1.0)


func be_quiet() -> void:
	_left = 0.0
	hide()


## Take the place whose upper middle is here in the world, or the nearest one that is free.
## Call it in every step in which the view may move.
func stand_at(at: Vector2) -> void:
	var view := WorldArt.view_of(self)
	var covers := _covers()
	var cause := [text, at, view, covers]
	if cause != _cause:
		_cause = cause
		_place = _free_place(at, view, covers)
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
	if clear_of.has_area():
		covers.append(clear_of.grow(GAP))
	return covers


## Between the edges of the view, whatever lies over them there.
func _plain(at: Vector2, view: Rect2) -> Rect2:
	return _between(at, view.position.x + MARGIN, view.end.x - MARGIN)


## In as few lines as go between these two sides, as near to `at` as they allow.
func _between(at: Vector2, left: float, right: float) -> Rect2:
	var room := minf(WIDEST, right - left)
	var needed := label_settings.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, label_settings.font_size).ceil()
	return Rect2(Vector2(roundf(clampf(at.x - needed.x / 2, left, maxf(left, right - needed.x))), at.y), needed)


## The words go up, down or aside, whichever is the shortest way out from under a cover.
func _free_place(at: Vector2, view: Rect2, covers: Array[Rect2]) -> Rect2:
	var plain := _plain(at, view)
	# What they are about may be out of sight, and then so are they.
	if not view.grow(-MARGIN).has_point(Vector2(view.get_center().x, at.y)):
		return plain
	var inside := view.grow(-GAP)
	if inside.encloses(plain) and not _meets(plain, covers):
		return plain
	var lefts: Array[float] = [view.position.x + MARGIN]
	var rights: Array[float] = [view.end.x - MARGIN]
	for cover in covers:
		lefts.append(cover.end.x)
		rights.append(cover.position.x)
	var bodies := _bodies(view)
	var best := plain
	var least := INF
	for left in lefts:
		for right in rights:
			if right - left < NARROWEST:
				continue
			var place := _between(at, left, right)
			var heights: Array[float] = [at.y, inside.position.y, inside.end.y - place.size.y]
			for other in covers + bodies:
				heights.append_array([other.position.y - place.size.y, other.end.y])
			for height in heights:
				place.position.y = height
				var way := (place.get_center() - plain.get_center()).abs()
				var cost := way.x + way.y
				if cost >= least or not inside.encloses(place) or _meets(place, covers):
					continue
				for body in bodies:
					cost += OVER_SOMEBODY if body.intersects(place) else 0.0
				if cost < least:
					least = cost
					best = place
	return best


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
