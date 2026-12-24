extends WorldFeature
## A round boulder in the only gap in the trees north of the path out of town, and the glade
## behind it, where the birds have their nests. Everybody walks past it from the first
## minutes on, and it is too heavy. Later a Mossbarrow stands there and leans on it. It could
## push through the thorns, but then the birds on its back would wake.
##
## Whoever leans on the boulder beside it, at the same time, gets it to move. That takes
## three times, and patience: it rests in between, and if somebody pushes then, the birds
## start up. The first time the familiar looks on, then it pushes from the wrong side, and
## then it has learned to move things, for good.
##
## Nobody battles here, and nobody joins.

## Something rolls or gives way.
signal moved
## Somebody leans on it, and it does not move.
signal held

const SPECIES := &"mossbarrow"
## World facts: how often the boulder has rolled on, 0 to 3, and that a bird has sat down
## on the player.
const ROLLED := &"boulder_rolled"
const BIRD_SAT := &"glade_bird_sat"

## The boulder in the gap, in the world, and how far to the left it has gone each time.
const PLACE := Vector2(1035, 297)
const GONE: Array[float] = [0.0, -24.0, -48.0, -108.0]
const PICTURES: Array[int] = [0, 1, 2, 4]
const BASE_MIDDLE := Vector2(0, -23)
const BASE_RADII := Vector2(77, 26)
const ROLL_SECONDS := 1.1
## Nobody gets in there, and nobody would be seen there, until the boulder is away.
const GLADE := Rect2(975, 54, 210, 196)
const NEST_TREE := Vector2(1023, 210)
## In front of all that, on the side of the path.
const OUTSIDE := Vector2(1125, 292)
const NEST_TREE_BASE := Rect2(990, 177, 66, 36)
## In the picture of the tree, counted from the middle of its lower edge in source pixels.
const NESTS: Array[Vector2] = [Vector2(-20, -49), Vector2(19, -53), Vector2(1, -68)]

## The feet of the Mossbarrow, counted from the boulder, and its way into the glade.
const LEANS := Vector2(123, -30)
const RESTS := Vector2(6, 0)
const WAY_HOME: Array[Vector2] = [Vector2(1122, 285), Vector2(1050, 276), Vector2(1056, 216), Vector2(1113, 171)]
const WALK_SPEED := 54.0
## Its birds, counted from its feet in source pixels.
const ON_ITS_BACK: Array[Vector2] = [Vector2(3, -32), Vector2(10, -30), Vector2(12, -41)]

const NEAR := 300.0
const FAR := 380.0
## The familiar comes along only this near, so that it is free for whoever stands at the mill.
const CALLS := 170.0
const REACH := 92.0
const NEST_REACH := 75.0
## It leans for so long, and then gets its breath back.
const LEAN_SECONDS := 5.0
const REST_SECONDS := 2.6
## Whoever pushes on while it rests has so long to notice.
const GRACE := 0.8
const BIRDS_UP_SECONDS := 2.6
## The familiar pushes against both of them for so long.
const WRONG_SECONDS := 2.0
## Where the familiar looks on from, counted from the boulder, and where it leans.
const LOOKS_ON := Vector2(-66, 48)
const WRONG_SIDE := Vector2(-90, -12)
## So far from its middle, above or below the player, so that both can be seen.
const RIGHT_SIDE := 18.0

## Standing still in the glade for so long brings a bird down, and it stays a while before
## anything is said.
const BIRD_COMES_AFTER := 2.0
const BIRD_SITS_SECONDS := 1.6
const BIRD_SPEED := 150.0
## Over the player's position, on the hat.
const HAT := Vector2(0, -63)

const TOO_HEAVY: PackedStringArray = [
	"A boulder, as round as a loaf, sits in the only gap between the trees. Something chirps behind it.",
	"{name} leans on it with all its weight. That is not very much.",
	"High up on the right the moss is rubbed off. Somebody wide has leaned there, more than once.",
]
const IT_LEANS: Array[PackedStringArray] = [
	["The Mossbarrow leans on the boulder, stops, and gets its breath back. Three birds are asleep on its back.",
		"It could push through the thorns beside the gap. Then the birds would wake, so it does not.",
		"Alone it is not enough. If somebody leaned on the same side, at the same time as it does..."],
	["The boulder has moved by a hand. The Mossbarrow looks at you, and then at the boulder, and leans on it again."],
	["One more time. Behind the boulder you can see the trunk with the nests."],
]
const MOVED: Array[PackedStringArray] = [
	["The boulder rolls on by a hand and settles. Nobody on the Mossbarrow's back has woken.",
		"{name} has looked at your boots the whole time, and at the four wide feet beside them. It gets up."],
	["It has rolled on again. One bird opens an eye and shuts it.",
		"{name} has pushed as well, and on the right side. It looks along its own back as if it were longer now."],
]
const WRONG: PackedStringArray = [
	"The boulder does not move at all. On its other side {name} pushes against you both, as hard as it can.",
	"The Mossbarrow looks at it for a long time. Then it makes a little room beside its foot.",
]
const LEARNED: PackedStringArray = [
	"The boulder rolls out of the gap and lies still. Three pairs of eyes open on the Mossbarrow's back, and close again.",
	"{name} has pale dust all over its back. It has learned to move heavy things, for good, as long as somebody leans on them with it.",
	"It is no stronger than before. It only knows now when to push. You have both walked past things that were waiting for that.",
]
const AT_HOME: PackedStringArray = [
	"The Mossbarrow lies in the sun with an empty back, and is a hill. It opens one eye for {name}, and moves its foot a little to the side.",
]
const NEST_LINES: PackedStringArray = [
	"An old trunk with a nest in every fork. They are last year's nests, and somebody is already mending them.",
	"The gap must have been open once. The birds could always fly in. The one who carries them could not.",
]
const BIRD_LINES: PackedStringArray = [
	"Something very light sits down on your hat. {name} holds its breath, and so do you.",
	"There is nothing to win here. It is only the best place to be sat upon for a long way around.",
]

enum Beat { REST, LEAN, STARTLED }

var thing := HeavyThing.new(PLACE, BASE_MIDDLE, BASE_RADII, Vector2.LEFT)
var _boulder: Sprite2D
var _barrow: VisibleCreature
var _birds: Array[Sprite2D] = []
var _words := WorldWords.new()
var _familiar: WorldFeature
var _beat := Beat.REST
var _beat_left := REST_SECONDS
var _too_soon := 0.0
## The familiar has found out that there is a right side.
var _knows_side := false
var _side := -1.0
var _wronged := 0.0
## 0 to 1 while the boulder rolls, or -1.
var _rolling := -1.0
## The next place on its way into the glade, or the size of WAY_HOME once it lies there.
var _on_way := 0
var _still := 0.0
var _sat := 0.0
## The bird that has come down, or -1.
var _visitor := -1
var _seconds := 0.0
var _busy := false
var _was_near := false


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	_boulder = WorldArt.stand(self, WorldArt.generated("boulder_0"), PLACE)
	_boulder.offset.y += HeavyThing.SORTS_AT
	var tree := WorldArt.stand(self, WorldArt.generated("nest_tree"), NEST_TREE)
	tree.name = "NestTree"
	_barrow = VisibleCreature.new()
	var definition := ContentCatalog.creature(SPECIES)
	_barrow.creature_name = definition.species_name
	_barrow.creature_texture = definition.battle_texture
	# It has nobody to notice, so it never starts a battle.
	_barrow.monitoring = false
	add_child(_barrow)
	for index in ON_ITS_BACK.size():
		var bird := WorldArt.stand(self, WorldArt.generated("bird_sleeps"), Vector2.ZERO)
		# Over the trees and over whoever it sits on.
		bird.z_index = 1
		_birds.append(bird)
	add_child(_words)
	_on_way = WAY_HOME.size() if is_open() else 0
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key == Familiar.GLOW_FACT:
			_show()
	)
	_show()


func is_open() -> bool:
	return session.familiar.moves_things()


## It comes once the familiar glows. Until then there is only the boulder.
func is_barrow_here() -> bool:
	return session.familiar.glows() or is_open()


func rolled() -> int:
	return GONE.size() - 1 if is_open() else clampi(session.world_state.get_fact(ROLLED, 0), 0, GONE.size() - 2)


func blocks(position_value: Vector2) -> bool:
	return (
		thing.blocks(position_value) or NEST_TREE_BASE.has_point(position_value)
		or (not is_open() and GLADE.has_point(position_value))
	)


## The glade was open in a game from before. Whoever closed it there goes on outside, because
## there is no way out of it yet.
func wakes_at(place: Vector2) -> Vector2:
	return OUTSIDE if blocks(place) else place


func mark_over(player_position: Vector2) -> Vector2:
	if _busy or _rolling >= 0.0:
		return NOBODY
	if not is_open():
		return WorldArt.over_height(thing.place, 38) if player_position.distance_to(thing.place) <= REACH else NOBODY
	if _is_home() and player_position.distance_to(_barrow.feet()) <= NEST_REACH:
		return _barrow.mark_place()
	return WorldArt.over_height(NEST_TREE, 72) if player_position.distance_to(NEST_TREE) <= NEST_REACH else NOBODY


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	if not is_open():
		_tell("The boulder", IT_LEANS[rolled()] if is_barrow_here() else TOO_HEAVY)
	elif _is_home() and player_position.distance_to(_barrow.feet()) <= NEST_REACH:
		_tell("Mossbarrow", AT_HOME)
	else:
		_tell("The old trunk", NEST_LINES)
	return true


func _physics_process(delta: float) -> void:
	_seconds += delta
	if _rolling >= 0.0:
		_roll(delta)
	if world.player.input_enabled:
		_words.pass_time(delta)
		if not is_open() and is_barrow_here() and _rolling < 0.0:
			_lean_along(delta)
		elif not is_open() and _rolling < 0.0:
			_feel(delta, thing.is_pushed(world.player.position, world.player.velocity))
		elif is_open() and _rolling < 0.0:
			_walk_home(delta)
			_wait_for_a_bird(delta)
	_show_barrow()
	_show_birds(delta)


# --- Leaning together ---------------------------------------------------------


func _lean_along(delta: float) -> void:
	var player := world.player
	var away := player.position.distance_to(PLACE)
	if away > (FAR if _was_near else NEAR):
		if _was_near:
			_leave_alone()
		return
	if not _was_near:
		_was_near = true
		if not session.journal.has_seen(SPECIES):
			session.journal.note_seen(SPECIES, "forest")
			session.save()
	var pushes := thing.is_pushed(player.position, player.velocity)
	_keep_time(delta, pushes)
	if pushes:
		_familiar.hurry_to(self)
	var is_beside := _send_familiar(pushes)
	var together := pushes and _beat == Beat.LEAN
	if together and _is_wrong():
		_wronged += delta
		together = false
		if _wronged >= WRONG_SECONDS and is_beside:
			_knows_side = true
			_tell(session.familiar.called(), WRONG)
			return
	# The last time takes three.
	if rolled() == GONE.size() - 2 and not is_beside:
		together = false
	_feel(delta, pushes and not together)
	var gives := thing.lean(delta, together)
	_boulder.offset.x = -_boulder.texture.get_width() / 2.0 - (int(thing.leaned / HeavyFeature.ROCK_SECONDS) % 2 if together else 0)
	if gives:
		_give_way()
	else:
		_say(pushes, together)


func _feel(delta: float, in_vain: bool) -> void:
	if thing.holds(delta, in_vain):
		held.emit()


## It leans, rests and leans again, and stops when the birds are up.
func _keep_time(delta: float, pushes: bool) -> void:
	if _beat == Beat.STARTLED and pushes:
		return
	_beat_left -= delta
	_too_soon = _too_soon + delta if pushes and _beat == Beat.REST else 0.0
	if _too_soon > GRACE:
		_set_beat(Beat.STARTLED, BIRDS_UP_SECONDS)
	elif _beat_left <= 0.0:
		if _beat == Beat.REST:
			_set_beat(Beat.LEAN, LEAN_SECONDS)
		else:
			_set_beat(Beat.REST, REST_SECONDS)


func _set_beat(beat: Beat, seconds: float) -> void:
	_beat = beat
	_beat_left = seconds
	_too_soon = 0.0


## The second time it helps from the wrong side, until it has seen what that does.
func _is_wrong() -> bool:
	return rolled() == 1 and not _knows_side


## Whether the familiar is wanted here by a player who stands there.
func calls(player_position: Vector2) -> bool:
	return not is_open() and is_barrow_here() and player_position.distance_to(PLACE) <= CALLS


## Returns whether it is where it should be now.
func _send_familiar(pushes: bool) -> bool:
	if not calls(world.player.position):
		_familiar.call_back(self)
		return false
	var leans := pushes and _beat == Beat.LEAN
	var place := PLACE + LOOKS_ON
	var pose := "idle_up"
	if _is_wrong():
		place = thing.place + WRONG_SIDE
		pose = "push_right" if leans else "idle_right"
	elif rolled() > 0:
		if not pushes:
			_side = -1.0 if world.player.position.y > PLACE.y + BASE_MIDDLE.y else 1.0
		place = thing.beside(_side * RIGHT_SIDE, HeavyFeature.OFF_LONG)
		pose = "push_left" if leans else "idle_left"
	return _familiar.send_to(self, place, pose) and _familiar.companion.position.distance_to(place) < 3.0


func _say(pushes: bool, together: bool) -> void:
	var at := world.player.position
	if _beat == Beat.STARTLED:
		_words.say("The birds have flown up. Let go, until they sit again.", at, 0.3)
	elif pushes and _beat == Beat.REST:
		_words.say("It gets its breath back. Wait until it leans again.", at, 0.3)
	elif together:
		_words.say("Together" + ".".repeat(1 + int(thing.leaned * 2.0) % HeavyFeature.DOTS), at, 0.3)
	elif pushes:
		_words.say("The boulder does not move at all.", at, 0.3)
	elif _beat == Beat.LEAN and at.distance_to(thing.place) < REACH + 60.0:
		_words.say("It leans on the boulder. Lean on the same side, now.", at, 0.3)


func _give_way() -> void:
	var stage := rolled() + 1
	_rolling = 0.0
	_set_beat(Beat.REST, REST_SECONDS)
	_boulder.offset.x = -_boulder.texture.get_width() / 2.0
	# Before the talk, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(ROLLED, stage)
	if stage == GONE.size() - 1:
		session.world_state.set_fact(Familiar.MOVE_FACT, true)
		session.journal.note_met(SPECIES, "leaned")
		session.journal.note_watched(SPECIES)
	session.save()
	_words.be_quiet()
	moved.emit()


func _roll(delta: float) -> void:
	var stage := rolled()
	_rolling = minf(_rolling + delta / ROLL_SECONDS, 1.0)
	var way := 1.0 - pow(1.0 - _rolling, 2.0)
	thing.place.x = snappedf(PLACE.x + lerpf(GONE[stage - 1], GONE[stage], way), ExplorationWorld.PIXEL)
	_boulder.position = thing.sorted_place()
	_boulder.texture = WorldArt.generated("boulder_%d" % roundi(lerpf(PICTURES[stage - 1], PICTURES[stage], way)))
	if _rolling < 1.0:
		return
	_rolling = -1.0
	if not is_open():
		_tell("", MOVED[stage - 1])
		return
	_familiar.call_back(self)
	_was_near = false
	_tell(session.familiar.called(), LEARNED)


func _leave_alone() -> void:
	_familiar.call_back(self)
	_was_near = false
	_wronged = 0.0
	thing.leaned = 0.0
	_words.be_quiet()
	_set_beat(Beat.REST, REST_SECONDS)


func _tell(speaker: String, lines: PackedStringArray) -> void:
	_busy = true
	await dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))
	_busy = false


# --- In the glade -------------------------------------------------------------


func _is_home() -> bool:
	return _on_way >= WAY_HOME.size()


func _walk_home(delta: float) -> void:
	if _is_home():
		return
	var feet := _barrow.feet().move_toward(WAY_HOME[_on_way], WALK_SPEED * delta)
	_barrow.position = feet - Vector2(0, VisibleCreature.GROUND)
	if feet == WAY_HOME[_on_way]:
		_on_way += 1


## One comes down to whoever stands still among them, by day.
func _wait_for_a_bird(delta: float) -> void:
	var player := world.player
	var is_calm := (
		_is_home() and GLADE.has_point(player.position) and player.velocity == Vector2.ZERO
		and not session.clock.is_night()
	)
	_still = _still + delta if is_calm else 0.0
	if _still < BIRD_COMES_AFTER:
		_visitor = -1
		_sat = 0.0
		return
	_visitor = 1
	if _birds[_visitor].position.distance_to(player.position + HAT) > 1.0:
		return
	_sat += delta
	if _sat >= BIRD_SITS_SECONDS and not session.world_state.get_fact(BIRD_SAT):
		session.world_state.set_fact(BIRD_SAT, true)
		session.journal.note_sheltered(SPECIES)
		session.save()
		_tell("", BIRD_LINES)


# --- What it looks like -------------------------------------------------------


func _show() -> void:
	var stage := rolled()
	thing.place.x = PLACE.x + GONE[stage]
	_boulder.position = thing.sorted_place()
	_boulder.texture = WorldArt.generated("boulder_%d" % PICTURES[stage])
	_barrow.visible = is_barrow_here()
	if _is_home():
		_barrow.position = WAY_HOME[-1] - Vector2(0, VisibleCreature.GROUND)
	_show_barrow()
	for index in _birds.size():
		_birds[index].visible = is_barrow_here()
		_birds[index].position = _bird_home(index)


func _show_barrow() -> void:
	if not _barrow.visible or not WorldArt.is_near_view(self, _barrow.position, 150.0):
		return
	if is_open() and _rolling < 0.0:
		var walks := not _is_home() and world.player.input_enabled
		var beat := int(_seconds / 0.25) % 2 if walks else 0
		var faces_right := not _is_home() and WAY_HOME[_on_way].x > _barrow.position.x + 3.0
		_barrow._pose(faces_right, Vector2i(0, -beat), 0)
		return
	var leans := _beat == Beat.LEAN and _was_near
	if _rolling < 0.0 or leans:
		_barrow.position = thing.place + LEANS + (Vector2.ZERO if leans else RESTS) - Vector2(0, VisibleCreature.GROUND)
	# It puts its feet down one after the other while it leans, and breathes slowly after it.
	var step := int(_seconds / 0.4) % 2 if leans else 0
	_barrow._pose(false, Vector2i(0, step), 1 if leans else 0)


## Where this bird belongs now.
func _bird_home(index: int) -> Vector2:
	if index == _visitor:
		return world.player.position + HAT
	if _is_home():
		return NEST_TREE + NESTS[index] * ExplorationWorld.PIXEL
	var on_back := _barrow.position + Vector2(0, VisibleCreature.GROUND) + ON_ITS_BACK[index] * ExplorationWorld.PIXEL
	if _beat == Beat.STARTLED and not is_open():
		var turn := _seconds * 2.2 + TAU * index / _birds.size()
		return on_back + Vector2(cos(turn) * 60.0, -54.0 + sin(turn) * 21.0)
	return on_back


func _show_birds(delta: float) -> void:
	if not is_barrow_here() or not WorldArt.is_near_view(self, _barrow.position, 240.0):
		return
	for index in _birds.size():
		var bird := _birds[index]
		var goal := _bird_home(index)
		var is_up := _beat == Beat.STARTLED and not is_open()
		var way := goal - bird.position
		# On its back they go along with it.
		var is_carried := not _is_home() and not is_up and way.length() < 9.0
		var flies := is_up or (not is_carried and way.length() > 1.0)
		var place := bird.position.move_toward(goal, BIRD_SPEED * delta) if flies else goal
		if place != bird.position:
			bird.position = place
		if flies and absf(way.x) > 1.0:
			bird.flip_h = way.x > 0.0
		var picture := "bird_flies_%d" % (int(_seconds / 0.12 + index) % 2)
		if not flies:
			var sleeps := session.clock.is_night() or not _is_home()
			picture = "bird_sleeps" if sleeps and index != _visitor else "bird_sits"
		_show_picture(bird, WorldArt.generated(picture))


func _show_picture(sprite: Sprite2D, texture: Texture2D) -> void:
	if sprite.texture != texture:
		sprite.texture = texture
		sprite.offset = Vector2(-(texture.get_width() / 2), -texture.get_height())
