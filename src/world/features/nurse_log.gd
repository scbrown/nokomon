extends HeavyFeature
## An old log across the path in Fernwood, where everybody has to walk around it. It is soft
## and full of moss, and very small Mosslings grow in it. This is the one thing in the way
## that is better left alone, and whoever looks at it can see that. So the familiar does not
## come by itself here, and the first answer leaves the log where it is.
##
## Whoever pushes it gets a straight path and nothing else. The small ones do not come back.
## The moss can still be laid in the shade, and that is remembered, see Remembrance.

## Something rolls or gives way.
signal moved

## World facts: LEFT or BROKEN once the player has answered, and the day of that.
const FACT := &"nurse_log"
const LEFT := "left"
const BROKEN := "broken"
const DAY := &"nurse_log_day"

const PLACE := Vector2(1167, 666)
const BASE_MIDDLE := Vector2(0, -15)
const BASE_RADII := Vector2(108, 14)
const REACH_SIDE := 126.0
## Only from close by, because creatures come up to the player on this path.
const REACH := 44.0
## So many days after they were left alone they have grown.
const GROWN_AFTER := 2

const LOOKED_AT: PackedStringArray = [
	"A log lies across the path, as soft as cake and full of moss. In the moss sit very small Mosslings, with two leaves each.",
	"They have never seen a boot before. It is eight steps around the log, and four over the place where it lies.",
]
const PAWS := "{name} puts both paws on the log to push, looks at who is sitting there, and takes them off again."
const QUESTION := "What will you do?"
const ANSWERS: PackedStringArray = ["Walk around it", "Push it off the path"]
const LEFT_ALONE: PackedStringArray = [
	"You walk around it. {name} walks around it, too, on the tips of its toes.",
]
const WILL_PUSH: PackedStringArray = [
	"{name} looks at you to see whether you mean it. Then it goes to the log, slowly.",
]
const GROWN: PackedStringArray = [
	"The big ones are as large as apples now, and look over the edge. One of them bows to {name}, or loses its balance.",
	"A path has worn itself into the grass around the log. More people than you walk there.",
]
const BREAKS: PackedStringArray = [
	"It does not roll. It comes apart under your hands, because there was only moss and patience left to hold it.",
	"The small ones are gone into the grass before you see where. {name} looks for them until you call it.",
	"The path is straight now. It saves you four steps.",
]
const PIECES: PackedStringArray = [
	"Two pieces of a log, and crumbs. The moss on them has turned brown. {name} walks past without looking.",
]
const TEND := "Lay the moss in the shade, and fetch it some water?"
const TEND_ANSWERS: PackedStringArray = ["Leave it", "Lay it in the shade"]
const TEND_SECONDS := 20.0
const TENDS: PackedStringArray = [
	"You turn the pieces over, with the moss to the north, and carry water to them in your hands. {name} pats the earth down where you have been.",
]
const TENDED: PackedStringArray = [
	"The pieces lie in the shade, and their moss is green again. Nobody sits in it. {name} looks every time.",
]

var _log: Sprite2D
## The player has said that they want to push it. It is not saved: whoever goes away has
## thought better of it.
var _wants_to_push := false


func _init() -> void:
	thing = HeavyThing.new(PLACE, BASE_MIDDLE, BASE_RADII, Vector2.UP)
	beside = Vector2(1185, 690)


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_log = WorldArt.stand(self, WorldArt.generated("nurse_log"), PLACE)
	begin()
	session.clock.turned.connect(_show)
	_show()


func is_moved() -> bool:
	return _answer() == BROKEN


func is_wanted() -> bool:
	return _wants_to_push and super()


func aside() -> float:
	return clampf(world.player.position.x - PLACE.x + 45.0, -90.0, 90.0)


func has_grown() -> bool:
	return _answer() == LEFT and session.clock.day - int(session.world_state.get_fact(DAY, 0)) >= GROWN_AFTER


func _answer() -> String:
	return str(session.world_state.get_fact(FACT, ""))


## Nothing of it is in the way any more once it is broken.
func blocks(position_value: Vector2) -> bool:
	return not is_moved() and thing.blocks(position_value)


func mark_over(player_position: Vector2) -> Vector2:
	var away := (player_position - PLACE - BASE_MIDDLE).abs()
	if _busy or away.x > REACH_SIDE or away.y > REACH:
		return NOBODY
	return WorldArt.over_height(PLACE, 32)


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	_look()
	return true


func _look() -> void:
	if is_moved():
		_look_at_pieces()
		return
	var lines := (GROWN if has_grown() else LOOKED_AT).duplicate()
	if not session.familiar.moves_things():
		tell("The log", lines)
		return
	lines.append(PAWS)
	await tell("The log", lines)
	_busy = true
	var pushes := await dialogue.choose(QUESTION, ANSWERS) == 1
	_busy = false
	_wants_to_push = pushes
	if pushes:
		tell("", WILL_PUSH)
		return
	if _answer().is_empty():
		_keep(LEFT)
	tell("", LEFT_ALONE)


func _look_at_pieces() -> void:
	if session.world_state.get_fact(Remembrance.LOG_TENDED):
		tell("The log", TENDED)
		return
	await tell("The log", PIECES)
	_busy = true
	var tends := await dialogue.choose(TEND, TEND_ANSWERS) == 1
	_busy = false
	if tends:
		session.world_state.set_fact(Remembrance.LOG_TENDED, true)
		session.clock.advance(TEND_SECONDS)
		session.save()
		tell("", TENDS)


func _keep(answer: String) -> void:
	session.world_state.set_fact(DAY, session.clock.day)
	session.world_state.set_fact(FACT, answer)
	session.save()


func _let_go() -> void:
	super()
	if world.player.position.distance_to(PLACE) > FAR:
		_wants_to_push = false


func rock(pixels: int) -> void:
	_log.offset.y = -_log.texture.get_height() - pixels


func give_way() -> void:
	_keep(BROKEN)
	_wants_to_push = false
	_show()
	moved.emit()
	tell("", BREAKS)


func _show() -> void:
	var picture := WorldArt.generated("nurse_log_broken" if is_moved() else "nurse_log_grown" if has_grown() else "nurse_log")
	_log.texture = picture
	_log.offset = Vector2(-(picture.get_width() / 2), -picture.get_height())
	# Whoever walks over the pieces is in front of them.
	_log.z_index = -1 if is_moved() else 0
