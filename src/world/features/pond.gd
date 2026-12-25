extends WorldFeature
## The ice pond south of Brassleaf. An old Mirewarden lives there, and nobody sees more of it
## than reeds. When somebody stands quite still on the jetty it comes up beside them. It lets
## the familiar climb onto its head, carries it out and sinks, slowly, and so the familiar
## learns to swim. Nobody battles here, and it wants nothing.
##
## A person does not swim here, and nobody in this game sits on somebody smaller than they
## are. The familiar takes the line of the ice cutters' raft across and puts it around the
## post on the far bank, and then the player pulls the raft over by hand.
##
## Over there the old route comes out of the water. A stone tells who took the small ones
## across, and in the evening one can see it. PondInside knows the place, PondWarden draws
## what shows of the Mirewarden.

## Somebody has gone into the water.
signal splashed

const SPECIES := PondWarden.SPECIES
## World facts: the player has been here, the line is around the far post, the stone has been
## read, and somebody was seen being taken across.
const FOUND := &"pond_found"
const LINE_ACROSS := &"pond_line_across"
const STONE_READ := &"pond_stone_read"
const FERRY_SEEN := &"pond_ferry_seen"

const DOOR := PondInside.DOOR
## Whoever walks down here goes to the pond.
const DOORWAY := Rect2(690, 1057, 66, 31)
## At the end of the fence, where one sees it from the lane.
const SIGN := Vector2(510, 1005)
const SIGN_BASE := Rect2(495, 993, 30, 12)
const SIGN_REACH := 57.0
const RUTS: Array[Vector2] = [Vector2(687, 1032)]
const FADE_SECONDS := 0.18

## In source pixels from here on.
## Where the reeds on its head stand among other reeds, and where it comes up at the jetty.
const LURKS := Vector2(112, 196)
const BESIDE := Vector2(182, 146)
const CARRIES_TO := Vector2(140, 184)
## Beside the jetty, where the player sees it float while they are told.
const FLOATS := Vector2(188, 146)
## The edge of the jetty from which the familiar steps over, and to which it swims back.
const JETTY_EDGE := Vector2(214, 134)
const COMES_IN := 5.0
## A step sends it back faster than it came.
const GOES_IN := 1.6
const CARRY_SPEED := 17.0
const PADDLES := 1.6
## After so long without a step it looks up, once the familiar has learned everything here.
const LOOKS_UP_AFTER := 2.0

## Around the far post, with the line behind it.
const AROUND_POST: Array[Vector2] = [Vector2(236, 288), Vector2(238, 300), Vector2(262, 300), Vector2(262, 284), Vector2(244, 284), Vector2(234, 296)]
const WAITS_AT := Vector2(230, 296)
## Beside the raft while the player pulls, from the middle of its deck.
const SWIMS_BESIDE := Vector2(-40, 2)

## The way of the evening: from the far bank, between the raft's two places, to the reeds.
const FERRY: PackedVector2Array = [Vector2(338, 262), Vector2(286, 226), Vector2(224, 214), Vector2(160, 176), Vector2(92, 128)]
const FERRY_SPEED := 21.0
const FERRY_PAUSE := 3.0
## Nobody is taken over the line while the raft is in the way, and no raft sets out while
## somebody is taken over it.
const RAFT_ROOM := Rect2(165, 0, 118, 400)
const PASSENGERS: Array[StringName] = [&"mossling", &"cindervole", &"brackenewt"]
const SEEN_AFTER := 4.0

const LINE_LIGHT := Color("#e2d3ad")
const LINE_DARK := Color("#9a7448")

const RAFT_REACH := Rect2(196, 112, 58, 78)
const STONE_REACH := Rect2(282, 276, 74, 36)
const HOLLOWS_REACH := Rect2(78, 280, 138, 50)

const SIGN_LINES: PackedStringArray = [
	"To the ice pond, down past the icehouse. \"Mind the jetty. In summer the ice is thin.\" Somebody found that funny enough to carve it.",
]
const ARRIVED: PackedStringArray = [
	"The track of the ice sledges ends at a pond, long and dark, with reeds on every side. A raft lies at the jetty.",
	"Something pale stands in the water on the far bank. {name} looks at it, and at the water, and sits down.",
]
const NO_LINE: PackedStringArray = [
	"The ice cutters pull themselves over on a line. It has come off the post on the far bank, and lies here in a coil.",
	"Your pole finds no ground. Somebody would have to swim the end across, and in these boots that is not you.",
]
const LEARNED: PackedStringArray = [
	"The reeds sink under it, slowly enough that it has time to notice. {name} paddles once, and again, and floats.",
	"{name} has learned to swim, for good. It can take a line across deep water now, and where a line goes, you can go.",
	"The water closes, and the reeds stand there as if nothing had happened. One of them shuts an eye.",
]
const STONE_LINES: PackedStringArray = [
	"Somebody very wide lies in the water, with reeds on their head. A row of others stands on their back: antlers first, two long ears last.",
	"So the old route did not end at the pond. The big ones swam, and one who lived here took the small ones over.",
	"Over the waves a low sun is cut into the stone. Whoever comes back in the evening may see why.",
]
const STONE_AGAIN: PackedStringArray = [
	"Antlers first, two long ears last, and a low sun over the waves. {name} sits down where the row ends.",
]
const HOLLOWS_DRY: PackedStringArray = [
	"Hollows in the bank, side by side: one as wide as a cart, the last no bigger than your hand. They all face the water.",
	"This is where they waited for their turn. In the grass behind there may be more, but it has closed over them.",
]
const HOLLOWS_WET: PackedStringArray = [
	"The rain stands in every hollow, from the widest to the smallest, and behind them two more shine out of the grass.",
	"For as long as it rains you can count how many waited here.",
]
const FERRY_LINES: PackedStringArray = [
	"It goes across without a wave, low in the water, and somebody small stands on its head and looks straight ahead.",
	"No line goes this way on any map, and no train ever stopped here. It has never stopped, either.",
]

const FERRY_FIRST := "Somebody is on their way across. The raft can wait."

enum Lesson { WAITING, STEPPING_OVER, CARRYING, PADDLING, SWIMMING_BACK, CLIMBING_OUT }

var _pond: PondInside
var _warden: PondWarden
var _familiar: WorldFeature
var _line: Node2D
var _shown_line := []
var _words := WorldWords.new()
var _shade: ColorRect
var _outside_view: Rect2i
var _is_inside := false
var _is_fading := false
var _lesson := Lesson.WAITING
## Seconds without a step on the jetty, as far as the Mirewarden has come.
var _still := 0.0
## After a step it goes back, and does not turn round halfway.
var _startled := 0.0
var _paddled := 0.0
var _rested := 0.0
## The next place on the way around the post, or -1 while nobody takes the line across.
var _turn := -1
## It swims beside the raft until the raft touches a bank.
var _is_hauling := false
var _ferried := 0.0
var _pause := 0.0
var _passenger := 0
var _seen := 0.0


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	for place in RUTS:
		WorldArt.lay(self, WorldArt.generated("pond_ruts"), place).z_index = WorldScenery.FLAT_Z
	WorldArt.stand(self, WorldArt.generated("pond_sign"), SIGN)
	_pond = PondInside.new()
	_pond.name = "Pond"
	add_child(_pond)
	_pond.is_line_fast = _knows(LINE_ACROSS)
	_warden = PondWarden.new()
	_warden.name = "Warden"
	_pond.add_child(_warden)
	_line = Node2D.new()
	_line.name = "Line"
	_line.z_index = WorldScenery.FLAT_Z
	_line.draw.connect(_draw_line)
	_pond.add_child(_line)
	add_child(_words)
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(PondInside.SHADE, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	var camera := world._camera
	_outside_view = Rect2i(
		camera.limit_left, camera.limit_top,
		camera.limit_right - camera.limit_left, camera.limit_bottom - camera.limit_top
	)
	# As with the icehouse, a saved game continues outside.
	session.saving.connect(func() -> void:
		if PondInside.has_place(world.player.position):
			session.player_position = DOOR
	)
	_begin_anew()


func blocks(position_value: Vector2) -> bool:
	return SIGN_BASE.has_point(position_value)


## What takes the key from here, or nothing.
func _thing_at(place: Vector2) -> StringName:
	if not PondInside.has_place(place):
		return &"sign" if place.distance_to(SIGN) <= SIGN_REACH else &""
	if PondInside.is_in(place, PondInside.MAT):
		return &"way_out"
	if not _pond.is_line_fast and _turn < 0 and _lesson in [Lesson.WAITING, Lesson.CLIMBING_OUT] and PondInside.is_in(place, RAFT_REACH):
		return &"raft"
	if PondInside.is_in(place, STONE_REACH):
		return &"stone"
	return &"hollows" if PondInside.is_in(place, HOLLOWS_REACH) else &""


func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading:
		return NOBODY
	match _thing_at(player_position):
		&"sign":
			return WorldArt.over_height(SIGN, 20)
		&"way_out":
			return PondInside.at(Vector2(PondInside.BY_WAY_IN.x, 10))
		&"raft":
			return PondInside.at(PondInside.COIL + Vector2(8, -4))
		&"stone":
			return WorldArt.over_height(PondInside.at(PondInside.STONE), 40)
		&"hollows":
			return PondInside.at(Vector2(156, 290))
	return NOBODY


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	match _thing_at(player_position):
		&"sign":
			dialogue.say("Signpost", SIGN_LINES)
		&"way_out":
			_go(DOOR, "up")
		&"raft":
			if session.familiar.swims():
				_send_with_line()
			else:
				_tell("", NO_LINE)
		&"stone":
			_read_stone()
		&"hollows":
			_tell("", HOLLOWS_WET if _pond.is_wet else HOLLOWS_DRY)
		_:
			return false
	return true


func _physics_process(delta: float) -> void:
	_fit_to_place()
	var player := world.player
	if _is_fading or not player.input_enabled:
		return
	_words.pass_time(delta)
	if not _is_inside:
		if DOORWAY.has_point(player.position) and player.velocity.normalized().y > 0.8:
			_go(PondInside.at(PondInside.BY_WAY_IN), "down")
		return
	if PondInside.is_in(player.position, PondInside.MAT) and player.velocity.y < 0.0:
		_go(DOOR, "up")
		return
	_pond.is_wet = session.clock.wetness() > 0.5
	_rested = _rested + delta if player.velocity == Vector2.ZERO else 0.0
	_haul(delta)
	if _turn >= 0:
		_take_line_across()
	elif _is_hauling:
		_swim_beside()
	if not session.familiar.swims() or _lesson == Lesson.CLIMBING_OUT:
		_teach(delta)
	elif _can_ferry():
		_ferry(delta)
	else:
		_lurk(delta)
	_warden.pass_time(delta)
	_show_line()


func _knows(fact: StringName) -> bool:
	return session.world_state.get_fact(fact) == true


# --- The lesson -----------------------------------------------------------------


func _teach(delta: float) -> void:
	match _lesson:
		Lesson.WAITING:
			_come_closer(delta)
		Lesson.STEPPING_OVER:
			_warden.goal = PondWarden.HEAD
			_familiar.send_to(self, _warden.top(), "idle_left")
			if _familiar.is_there(self):
				_lesson = Lesson.CARRYING
				_words.say("Somebody has room for it.", world.player.position)
		Lesson.CARRYING:
			_warden.place = _warden.place.move_toward(CARRIES_TO, CARRY_SPEED * delta)
			_familiar.carry(self, _warden.top(), "idle_left")
			if _warden.place == CARRIES_TO:
				_warden.goal = PondWarden.HIDDEN
				if _warden.out <= PondWarden.TOP:
					_lesson = Lesson.PADDLING
					_paddled = 0.0
					splashed.emit()
		Lesson.PADDLING:
			# In a small circle, wherever its legs take it.
			_paddled += delta
			var round_it := Vector2.LEFT.rotated(_paddled / PADDLES * TAU) * Vector2(7, 4) + Vector2(7, 0)
			var way := ["up", "right", "down", "left"][int(_paddled / PADDLES * 4.0) % 4] as String
			_familiar.carry(self, PondInside.at(CARRIES_TO + round_it), "swim_" + way)
			if _paddled >= PADDLES:
				_lesson = Lesson.SWIMMING_BACK
		Lesson.SWIMMING_BACK:
			_warden.goal = PondWarden.REEDS
			_warden.place = _warden.place.move_toward(LURKS, CARRY_SPEED * delta)
			_familiar.send_to(self, PondInside.at(FLOATS), "swim_right")
			if _familiar.is_there(self):
				_learn()
		Lesson.CLIMBING_OUT:
			# Only now, because the words say that it floats.
			_lurk(delta)
			_familiar.send_to(self, PondInside.at(JETTY_EDGE), "idle_right")
			if _familiar.is_there(self):
				_lesson = Lesson.WAITING
				_familiar.call_back(self)


## Whoever moves sees only reeds.
func _come_closer(delta: float) -> void:
	var player := world.player
	var is_on_jetty := PondInside.is_wood(player.position)
	var is_still := is_on_jetty and player.velocity == Vector2.ZERO
	if is_still and _startled <= 0.0:
		_still = minf(_still + delta, COMES_IN)
		if _still > 0.6:
			_words.say("One of the reeds has eyes." if _still > COMES_IN * 0.4 else "One clump of the reeds has moved.", player.position)
	else:
		if _still > COMES_IN * 0.2 and _startled <= 0.0:
			_startled = GOES_IN
		_startled -= delta
		_still = maxf(_still - delta * COMES_IN / GOES_IN, 0.0)
		if _startled > 0.0 and is_on_jetty:
			_words.say("Only reeds. Stand still, and they may come closer.", player.position)
	var part := _still / COMES_IN
	_warden.faces_right = true
	_warden.place = LURKS.lerp(BESIDE, smoothstep(0.0, 1.0, part))
	_warden.goal = PondWarden.REEDS if part < 0.4 else (PondWarden.EYES if part < 0.9 else PondWarden.HEAD)
	if _still >= COMES_IN and _warden.out == PondWarden.HEAD:
		_lesson = Lesson.STEPPING_OVER
		_words.be_quiet()


func _learn() -> void:
	_lesson = Lesson.CLIMBING_OUT
	_still = 0.0
	session.world_state.set_fact(Familiar.SWIM_FACT, true)
	session.journal.note_seen(SPECIES, "pond")
	session.journal.note_met(SPECIES, "ferried")
	session.journal.note_watched(SPECIES)
	session.save()
	_tell(session.familiar.called(), LEARNED)


## The reeds are back where they were, and look up when nobody moves.
func _lurk(delta: float) -> void:
	_warden.rider = null
	_warden.faces_right = true
	if _warden.place.distance_to(LURKS) > 1.0:
		_warden.goal = PondWarden.REEDS
		_warden.place = _warden.place.move_toward(LURKS, CARRY_SPEED * delta)
	else:
		_warden.goal = PondWarden.EYES if _rested > LOOKS_UP_AFTER else PondWarden.REEDS


# --- The raft -------------------------------------------------------------------


func _send_with_line() -> void:
	_lesson = Lesson.WAITING
	_turn = 0
	splashed.emit()
	_words.say("%s takes the end of the line between its teeth." % session.familiar.called(), world.player.position)


func _take_line_across() -> void:
	_familiar.send_to(self, PondInside.at(AROUND_POST[_turn]), "idle_up")
	if not _familiar.is_there(self):
		return
	_turn += 1
	if _turn < AROUND_POST.size():
		return
	_turn = -1
	_pond.is_line_fast = true
	session.world_state.set_fact(LINE_ACROSS, true)
	session.save()
	_familiar.send_to(self, PondInside.at(WAITS_AT), "rest_up")
	_words.say("Twice around the post. Walk on, and you pull the raft.", world.player.position, 4.0)


## The first time it waits on the far bank. Otherwise it goes into the water beside the raft.
func _haul(delta: float) -> void:
	var player := world.player
	if _is_way_taken():
		if player.velocity.y != 0.0 and _pond.is_on_raft(player.position):
			_words.say(FERRY_FIRST, player.position)
		return
	if _words.text == FERRY_FIRST:
		_words.end_soon()
	var pulled := _pond.pull(player.position, player.velocity.y * delta)
	if pulled == Vector2.ZERO:
		return
	player.position += pulled
	var is_docked := _pond.raft == 0.0 or _pond.raft == PondInside.WAY_ACROSS
	if is_docked:
		_is_hauling = false
		_familiar.call_back(self)
	elif not _is_hauling and not _waits_over_there():
		_is_hauling = true
		splashed.emit()


## Whoever is under way goes first: the raft stays at its bank until they are past.
func _is_way_taken() -> bool:
	var is_docked := _pond.raft == 0.0 or _pond.raft == PondInside.WAY_ACROSS
	return is_docked and _warden.rider != null and RAFT_ROOM.has_point(_warden.place)


func _waits_over_there() -> bool:
	return _familiar._sender == self and _familiar.companion.position.y > PondInside.at(Vector2(0, PondInside.DEEP.end.y)).y


func _swim_beside() -> void:
	var is_north := world.player.ahead().y < 0.0
	_familiar.send_to(self, _pond.deck_middle() + SWIMS_BESIDE * PondInside.PIXEL, "swim_up" if is_north else "swim_down")


## From ring to ring, or to the teeth of who takes it across. A loose line lies in its coil.
func _show_line() -> void:
	var from := PondInside.at(PondInside.NEAR_POST + PondInside.RING)
	var to := from
	if _pond.is_line_fast:
		to = PondInside.at(PondInside.FAR_POST + PondInside.RING)
	elif _turn >= 0:
		to = (_familiar.companion.position + Vector2(0, -18)).round()
	if _shown_line != [from, to]:
		_shown_line = [from, to]
		_line.queue_redraw()


func _draw_line() -> void:
	if _shown_line.is_empty() or _shown_line[0] == _shown_line[1]:
		return
	var pixel := float(PondInside.PIXEL)
	var from: Vector2 = _shown_line[0]
	var way: Vector2 = _shown_line[1] - from
	var steps := int(maxf(absf(way.x), absf(way.y)) / pixel)
	for index in steps + 1:
		var part := index / float(maxi(steps, 1))
		# It hangs through a little, to the side as one looks down on it.
		var place := from + way * part + Vector2(-4.0 * part * (1.0 - part) * 4.0 * pixel, 0)
		place = place.snappedf(pixel)
		_line.draw_rect(Rect2(place, Vector2(1, 1) * pixel), LINE_LIGHT if index % 3 != 0 else LINE_DARK)


# --- What lies over there ---------------------------------------------------------


func _read_stone() -> void:
	var is_first := not _knows(STONE_READ)
	if is_first:
		session.world_state.set_fact(STONE_READ, true)
		session.save()
	_tell("", STONE_LINES if is_first else STONE_AGAIN)


func _can_ferry() -> bool:
	# Whoever is on the way arrives, also when it gets dark meanwhile.
	return _ferried > 0.0 or (_knows(STONE_READ) and session.clock.part() == WorldClock.Part.EVENING)


## One after the other, for as long as it is evening.
func _ferry(delta: float) -> void:
	_warden.faces_right = false
	if _pause > 0.0 or _ferried == 0.0:
		_pause -= delta
		_warden.goal = PondWarden.HIDDEN
		if _pause > 0.0 or _warden.out > PondWarden.HIDDEN:
			return
		_warden.rider = ContentCatalog.creature(PASSENGERS[_passenger]).battle_texture
		_ferried = 0.001
	var whole := TrackLog.length_of(FERRY)
	var next := TrackLog.along(FERRY, minf(_ferried + FERRY_SPEED * delta, whole))
	_warden.goal = PondWarden.HEAD
	_warden.place = TrackLog.along(FERRY, _ferried)
	var is_raft_away := _pond.raft > 0.0 and _pond.raft < PondInside.WAY_ACROSS
	if _warden.out < PondWarden.HEAD or (is_raft_away and RAFT_ROOM.has_point(next)):
		return
	_ferried += FERRY_SPEED * delta
	_seen += delta
	if _ferried >= whole:
		# Somebody hops off among the reeds, and it goes down to fetch the next.
		_warden.rider = null
		_ferried = 0.0
		_pause = FERRY_PAUSE
		_passenger = (_passenger + 1) % PASSENGERS.size()
	if _seen >= SEEN_AFTER and not _knows(FERRY_SEEN):
		session.world_state.set_fact(FERRY_SEEN, true)
		session.journal.note_hour(SPECIES, "ferries")
		session.save()
		_tell("", FERRY_LINES)


# --- In and out -------------------------------------------------------------------


func _go(place: Vector2, facing: String) -> void:
	_is_fading = true
	_words.be_quiet()
	_familiar.call_back(self)
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	await _fade_to(1.0).finished
	world.player.position = place
	world.player.face(facing)
	_is_inside = PondInside.has_place(place)
	_arrange()
	_is_fading = false
	_fade_to(0.0)
	if _is_inside and not _knows(FOUND):
		session.world_state.set_fact(FOUND, true)
		session.save()
		_tell("", ARRIVED)


## Another feature may move the player away at any time.
func _fit_to_place() -> void:
	var is_inside := PondInside.has_place(world.player.position)
	if is_inside == _is_inside or _is_fading:
		return
	_is_inside = is_inside
	if is_inside or ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		_arrange()


## What is different in here: the camera, where the player can walk, and the creatures
## outside, which rest.
func _arrange() -> void:
	world.player.indoor_limits = _pond.limit_step if _is_inside else Callable()
	world._wild.set_physics_process(not _is_inside)
	_familiar.is_deep = _pond.is_water if _is_inside else Callable()
	_begin_anew()
	var view := _outside_view
	if _is_inside:
		view = Rect2i(PondInside.at(PondInside.VIEW.position), PondInside.VIEW.size * PondInside.PIXEL)
	var camera := world._camera
	camera.limit_left = view.position.x
	camera.limit_top = view.position.y
	camera.limit_right = view.end.x
	camera.limit_bottom = view.end.y
	camera.reset_smoothing()


## How everything is when somebody comes. Whoever was over there has come back on the raft.
func _begin_anew() -> void:
	_lesson = Lesson.WAITING
	_still = 0.0
	_startled = 0.0
	_seen = 0.0
	_ferried = 0.0
	_pause = 0.0
	_turn = -1
	_is_hauling = false
	_pond.raft = 0.0
	_pond.is_wet = session.clock.wetness() > 0.5
	_warden.rider = null
	_warden.place = LURKS
	_warden.goal = PondWarden.REEDS
	_warden.out = PondWarden.REEDS
	_warden.pass_time(0.0)
	_show_line()


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade


func _tell(speaker: String, lines: PackedStringArray) -> void:
	dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))
