extends WorldFeature
## The old graves north of the grove, and the way over the fen behind them. An Ampust counts
## the stones there and comes to one more than there are. Whoever stands still with it at
## the end of the row sees whom it counts, and so the familiar learns to show who was here
## before. Nobody battles here, and nothing can be missed: it begins again at the first.
##
## Once the seventh stone lies where it belongs, the first in the row comes for the small
## one from dusk until the morning and goes over the fen, and the moss bears whoever walks
## behind her. By day there is no way. FenInside knows the place and FenWalk the way.

## Somebody begins to be seen here, and goes away again.
signal came
signal went
## The moss comes up for whoever is taken over, and goes under behind them.
signal moss_rose
signal moss_sank

## World facts: the player has been here, the seventh stone is laid, the fen was crossed, and
## the stone on the far bank has been read.
const FOUND := &"graves_found"
const STONE_LAID := &"graves_stone_laid"
const CROSSED := &"fen_crossed"
const STONE_READ := &"fen_stone_read"

const SPECIES := &"ampust"
const LAST_IN_THE_ROW := &"befriended_drovewyrm"

const DOOR := FenInside.DOOR
## Whoever walks up here goes to the graves.
const DOORWAY := Rect2(1695, 0, 60, ExplorationWorld.HEAD_ROOM + 3)
const SIGN := Vector2(1776, 99)
const SIGN_BASE := Rect2(1758, 87, 36, 12)
const SIGN_REACH := 57.0
## Around the gap: the stone and two trees stand where one could walk before there was one.
const GAP := Rect2(1608, 0, 288, 105)
const FADE_SECONDS := 0.18

const LEAD_SHEET: Texture2D = preload("res://assets/gen/spirits/lead_sheet.png")
const YOUNG_SHEET: Texture2D = preload("res://assets/gen/spirits/young_sheet.png")
const STEP: Texture2D = preload("res://assets/gen/spirits/fen_step.png")
const ROWS: Dictionary[String, int] = {"down": 0, "up": 1, "right": 2, "left": 2}
const WALK: Array[int] = [1, 0, 2, 0]
const LYING := 3
const PICTURES_PER_SECOND := 5.0

## In source pixels from here on.
## Behind a stone, so that one still sees the stone.
const BEHIND_STONE := Vector2(0, -12)
const COUNT_SPEED := 40.0
const COUNT_SECONDS := 1.1
## It waits at the empty place for so long, and for as long as somebody is there.
const SEVENTH_SECONDS := 5.0
const NUMBERS: PackedStringArray = ["One.", "Two.", "Three.", "Four.", "Five.", "Six.", "Seven."]
const COUNT_WORDS_ABOVE := -147.0
const AT_SEVENTH := 62.0
const SEEN_AFTER := 3.0
const YOUNG_LIES := Vector2(251, 408)
const FAMILIAR_SITS := Vector2(224, 420)
const LAY_REACH := 52.0

const YOUNG_BEHIND := 25.0
const YOUNG_BESIDE := Vector2(-28, 10)
const GO_TO_REST := 48.0
## Between two cushions of moss, and how fast one comes up or goes under.
const STEP_GAP := 12.0
const STEP_SPEED := 2.4
const PRINT := Color("#e2f2e6")

const GRAVES_REACH := Rect2(44, 396, 176, 34)
const EDGE_REACH := Rect2(262, 344, 76, 26)
const STONE_REACH := Rect2(276, 60, 62, 32)

const SIGN_LINES: PackedStringArray = [
	"A low stone, and on it hoof, paw and boot. Behind it a path goes in under the trees, and it is hardly a path any more.",
]
const ARRIVED: PackedStringArray = [
	"Six low stones stand in a row at the edge of a fen, from the tallest to the smallest. Behind them the moss is wet and goes on for a long way.",
	"{friend} is here. It sits down behind the first stone, upright as a jackal, looks at it for a while, and goes on to the next.",
]
const ARRIVED_AS_A_STRANGER: PackedStringArray = [
	"Six low stones stand in a row at the edge of a fen, from the tallest to the smallest. Behind them the moss is wet and goes on for a long way.",
	"An Ampust sits behind the first stone, upright as a jackal. It looks at it for a while, and goes on to the next.",
]
const GRAVES_LINES: PackedStringArray = [
	"A hoof, a paw, a boot, a wing, a fish and a tail, each cut by another hand. Nobody has cut a name.",
	"These are the ones who did not get any farther. Somebody else stopped each time, and looked for a stone.",
]
const ONE_TOO_MANY := "Six stones, and seven who are counted. At the end of the row there is only grass."
const ALL_SEVEN := "Six stones with a sign, and a seventh without one."
const LEARNED: PackedStringArray = [
	"The grass at the end of the row is pressed flat, and in it lies somebody small, with light spots on their back. They look at you, and at {name}, and are not afraid.",
	"So that is the seventh. Nobody had a stone that was small enough, and nobody has counted this one since, except {friend}.",
	"{name} has learned to show who was here before, for good. When it sits down beside nobody, stand still with it for a moment.",
	"The wind goes over the stones. It is the same wind as before, but there is more in it.",
]
const LAY_QUESTION := "A flat stone lies at the edge of the fen, no longer than your hand. Lay it at the end of the row?"
const LAY_ANSWERS: PackedStringArray = ["Not yet", "Lay the stone"]
const LAID: PackedStringArray = [
	"It has no sign, and it is not straight. The small one smells at it, and then puts its chin on it.",
	"{friend} sits behind it for a long time. Then it goes back to the first and begins again. It is still counting, but it does not stop here any more as if something were wrong.",
	"Out on the fen the moss moves, though there is no wind. Somebody may come for the small one, once it is dusk.",
]
const EDGE_LINES: PackedStringArray = [
	"The moss gives under your boot, and brown water comes up around it. Nobody gets over here.",
	"And yet the bank is worn down in just this place, as wide as a cart, as if a great many had gone straight on.",
]
const WAITS := "She looks at the end of the row, where there is no stone, and does not set out."
const LEAD_WORDS: PackedStringArray = [
	"Somebody stands at the edge of the fen, with more on her head than any of the herd has now. The small one gets up, stretches, and goes to her.",
	"She does not look at you. She sets one foot on the moss, where there is no way, and the moss holds.",
	"It holds behind her, too. {name} already has one paw on it.",
]
const FOLLOW := "Go after her. The moss bears you where she has walked."
const COMES_BACK := "She has turned round, and comes back to the bank."
const WANTS_BACK := "She gets up, and goes ahead of you again."
const ARRIVED_OVER_THERE: PackedStringArray = [
	"She lies down in a hollow that has her shape, and the small one in the one beside it. It fits, too.",
	"Behind you the moss goes under, one step after the other. When you want to go back, walk to the edge. She will not let you stay behind.",
]
const STONE_LINES: PackedStringArray = [
	"Antlers, worn almost flat by many hands. Under them are notches, four rows of ten: each time that she went in front, somebody cut one.",
	"Then there is a long bar across the whole stone, as the railway bank lies across the path. Under it there is nothing.",
]
const STONE_AFTER: Dictionary[String, String] = {
	PathDecision.UNDECIDED: "So that autumn she stood before the bank until the snow came, with all of them behind her. Then she turned round, and got as far as this.",
	PathDecision.THROUGH: "So that autumn she stood before the bank until the snow came. Now there is an arch in it. {name} looks from the stone to her, as if somebody should tell her.",
	PathDecision.AROUND: "So that autumn she stood before the bank until the snow came. She never once took them over the hill, in forty years. She will have known why.",
	PathDecision.LANE: "So that autumn she stood before the bank until the snow came. They pass there again now, at night, between two ropes. She would have gone in front all the same.",
}
const LAST_IS_CUT_HERE := "Quite low, half in the moss, somebody long goes last in the row, with four stones on their back. You know who that is."
const STONE_AGAIN := "Four rows of ten, and a bar. She lies in her hollow with her eyes half shut, and keeps one ear turned to the south."

var _fen: FenInside
var _familiar: WorldFeature
var _counter: ClinicGuest
var _count := 0
## Seconds that it has sat where it is now.
var _sat := 0.0
var _hop := 0.0
var _count_words := WorldWords.new()
var _words := WorldWords.new()
var _young: SpiritShape
var _young_place := YOUNG_LIES
## It has its stone since this visit, and lies there until it is fetched.
var _young_rests := false
var _lead: SpiritShape
var _lead_place := FenWalk.WAY[0]
var _facing: Dictionary[SpiritShape, String] = {}
var _seconds := 0.0
var _still := 0.0
var _steps: Node2D
## How far each cushion of moss is out of the water, from 0 to 1.
var _firm: Array[float] = []
var _is_bearing := false
var _shade: ColorRect
var _outside_view: Rect2i
var _is_inside := false
var _is_fading := false


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	WorldArt.stand(self, WorldArt.generated("farm/waystone_tracks"), SIGN)
	_fen = FenInside.new()
	_fen.name = "Fen"
	add_child(_fen)
	_fen.is_stone_laid = _knows(STONE_LAID)
	_steps = Node2D.new()
	_steps.name = "Steps"
	_steps.z_index = WorldScenery.FLAT_Z
	_steps.draw.connect(_draw_steps)
	_fen.add_child(_steps)
	_firm.resize(int(FenWalk.length() / STEP_GAP) + 1)
	_young = _add_spirit("Young", YOUNG_SHEET, 32, Vector2i(9, 3))
	_lead = _add_spirit("Lead", LEAD_SHEET, 48, Vector2i(17, 5))
	_count_words.stays_above = true
	_count_words.above = COUNT_WORDS_ABOVE
	add_child(_count_words)
	add_child(_words)
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(FenInside.SHADE, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	var camera := world._camera
	_outside_view = Rect2i(
		camera.limit_left, camera.limit_top,
		camera.limit_right - camera.limit_left, camera.limit_bottom - camera.limit_top
	)
	# As with the ice pond, a saved game continues outside.
	session.saving.connect(func() -> void:
		if FenInside.has_place(world.player.position):
			session.player_position = DOOR
	)


func _add_spirit(called: String, sheet: Texture2D, side: int, glow: Vector2i) -> SpiritShape:
	var spirit := SpiritShape.new(sheet, Vector2i(side, side), glow)
	spirit.name = called
	spirit.came.connect(came.emit)
	spirit.went.connect(went.emit)
	_fen.add_child(spirit)
	_facing[spirit] = "left"
	return spirit


func blocks(position_value: Vector2) -> bool:
	return SIGN_BASE.has_point(position_value)


## A game from before the gap may have been closed where the stone or a tree is now.
func wakes_at(place: Vector2) -> Vector2:
	return DOOR if GAP.has_point(place) and world._is_blocked(place) else place


## What takes the key from here, or nothing.
func _thing_at(place: Vector2) -> StringName:
	if not FenInside.has_place(place):
		return &"sign" if place.distance_to(SIGN) <= SIGN_REACH else &""
	var inside := FenInside.inside(place)
	if FenInside.MAT.has_point(inside):
		return &"way_out"
	if session.familiar.shows_spirits() and not _knows(STONE_LAID) and inside.distance_to(FenInside.SEVENTH) <= LAY_REACH:
		return &"seventh"
	if GRAVES_REACH.has_point(inside):
		return &"graves"
	if EDGE_REACH.has_point(inside) and not _lead.visible and not _fen.walk.is_under_way:
		return &"edge"
	return &"stone" if STONE_REACH.has_point(inside) else &""


func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading:
		return NOBODY
	match _thing_at(player_position):
		&"sign":
			return WorldArt.over_height(SIGN, 36)
		&"way_out":
			return FenInside.at(Vector2(FenInside.BY_WAY_IN.x, 452))
		&"seventh":
			return WorldArt.over_height(FenInside.at(FenInside.SEVENTH), 14)
		&"graves":
			return WorldArt.over_height(FenInside.at(Vector2(126, 408)), 24)
		&"edge":
			return FenInside.at(Vector2(300, 334))
		&"stone":
			return WorldArt.over_height(FenInside.at(FenInside.STONE), 48)
	return NOBODY


func is_busy() -> bool:
	return _is_fading


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	match _thing_at(player_position):
		&"sign":
			dialogue.say("", SIGN_LINES)
		&"way_out":
			_go(DOOR, "down")
		&"seventh":
			_lay_stone()
		&"graves":
			_tell(GRAVES_LINES + PackedStringArray([ALL_SEVEN if _knows(STONE_LAID) else ONE_TOO_MANY]))
		&"edge":
			_tell(EDGE_LINES)
		&"stone":
			_read_stone()
		_:
			return false
	return true


func _physics_process(delta: float) -> void:
	_fit_to_place()
	var player := world.player
	if _is_fading or not player.input_enabled:
		return
	_words.pass_time(delta)
	_count_words.pass_time(delta)
	if not _is_inside:
		if DOORWAY.has_point(player.position) and player.velocity.normalized().y < -0.8:
			_go(FenInside.at(FenInside.BY_WAY_IN), "up")
		return
	if FenInside.is_in(player.position, FenInside.MAT) and player.velocity.y > 0.0:
		_go(DOOR, "down")
		return
	_seconds += delta
	_count_stones(delta)
	if not session.familiar.shows_spirits():
		_teach(delta)
	else:
		_walk_over(delta)
	_young.pass_time(delta)
	_lead.pass_time(delta)
	_move_steps(delta)


func _knows(fact: StringName) -> bool:
	return session.world_state.get_fact(fact) == true


# --- The one who counts -----------------------------------------------------------


## The player's own, wherever it waits otherwise, or one that nobody knows.
func _ampust() -> CreatureInstance:
	for friend: CreatureInstance in session.friends():
		if friend.definition.id == SPECIES:
			return friend
	return null


func _seat_counter() -> void:
	if _counter != null:
		_counter.queue_free()
		_counter = null
	if not _is_inside:
		return
	var friend := _ampust()
	_counter = ClinicGuest.new(friend if friend != null else CreatureInstance.new(ContentCatalog.creature(SPECIES), 1))
	_counter.name = "Counter"
	_fen.add_child(_counter)
	_count = 0
	_sat = 0.0
	_counter.stand_at(_seat(0))


static func _seat(number: int) -> Vector2:
	var stone := FenInside.SEVENTH
	if number < FenInside.GRAVES.size():
		stone = Vector2(FenInside.GRAVES[number][1], FenInside.GRAVES[number][2])
	return FenInside.at(stone + BEHIND_STONE)


## From the first to the last, and again from the first.
func _count_stones(delta: float) -> void:
	var seat := _seat(_count)
	var from := _counter.feet()
	if from.distance_to(seat) > 0.5:
		_hop += delta
		_counter.stand_at(from.move_toward(seat, COUNT_SPEED * FenInside.PIXEL * delta * (3.0 if _count == 0 else 1.0)))
		var is_up := fmod(_hop, VisibleCreature.HOP_SECONDS) > VisibleCreature.HOP_SECONDS / 2
		_counter._pose(seat.x > from.x, Vector2i(0, -1 if is_up else 0), 1)
		_sat = 0.0
		return
	if _sat == 0.0:
		_counter._pose(_counter._faces_right, Vector2i.ZERO, 0)
		_count_words.say(NUMBERS[_count], seat, 1.0)
	_sat += delta
	var is_last := _count == NUMBERS.size() - 1
	if _sat < (SEVENTH_SECONDS if is_last else COUNT_SECONDS):
		return
	if is_last and not session.familiar.shows_spirits() and _is_at_seventh():
		return
	_count = (_count + 1) % NUMBERS.size()
	_sat = 0.0


func _is_at_seventh() -> bool:
	return FenInside.inside(world.player.position).distance_to(FenInside.SEVENTH) <= AT_SEVENTH


## Whoever stands still at the empty place when it counts seven sees whom it counts.
func _teach(delta: float) -> void:
	_show_young_lying()
	var player := world.player
	var is_counted := _count == NUMBERS.size() - 1 and _sat > 0.0
	if not is_counted or not _is_at_seventh():
		_forget()
		return
	_familiar.send_to(self, FenInside.at(FAMILIAR_SITS), "rest_right")
	world._camera.show_too(Rect2(FenInside.at(FAMILIAR_SITS), Vector2.ZERO).grow_individual(36, 45, 36, 12))
	if player.velocity != Vector2.ZERO:
		if _still > 0.6:
			_words.say("There was somebody. Stand still, and look where it looks.", player.position)
		_still = 0.0
	else:
		_still += delta
		if _still > 0.6 and not _words.is_saying():
			_words.say("It has counted the grass. Keep still.", player.position, SEEN_AFTER)
	_young.show_as_clear(clampf(_still / SEEN_AFTER, 0.0, 1.0) * 0.9)
	if _still >= SEEN_AFTER:
		_learn()


func _forget() -> void:
	_still = 0.0
	_young.show_as_clear(0.0)
	_familiar.call_back(self)


func _learn() -> void:
	_still = 0.0
	_young.is_wanted = true
	_familiar.call_back(self)
	session.world_state.set_fact(Familiar.REVEAL_FACT, true)
	session.journal.note_spirit(SpiritSights.YOUNG)
	session.save()
	_words.be_quiet()
	_tell(LEARNED)


func _lay_stone() -> void:
	# The first answer changes nothing.
	if await dialogue.choose(LAY_QUESTION, LAY_ANSWERS) == 0:
		return
	_young_rests = true
	session.world_state.set_fact(STONE_LAID, true)
	_fen.is_stone_laid = true
	session.save()
	_tell(LAID)


# --- Over the fen -------------------------------------------------------------------


func _is_dusk() -> bool:
	return session.clock.part() != WorldClock.Part.MORNING


func _walk_over(delta: float) -> void:
	var walk := _fen.walk
	var place := FenInside.inside(world.player.position)
	var bank := FenInside.bank_at(world.player.position)
	var is_laid := _knows(STONE_LAID)
	# Whoever is over there or on the way is brought back, whatever the hour.
	_lead.is_wanted = _is_dusk() or walk.is_under_way or bank != FenWalk.Bank.NEAR
	if not _lead.is_wanted and _lead.clearness == 0.0:
		walk.begin_anew(FenWalk.Bank.NEAR)
		_lead_place = walk.place()
	if not is_laid:
		_show_young_lying()
		_young.is_wanted = true
		_show(_lead, "left", 0)
		if _lead.clearness > 0.5 and place.distance_to(_lead_place) < 100.0:
			_words.say(WAITS, world.player.position)
		return
	if _lead.is_wanted:
		_take_along(delta, place, bank)
	_young.is_wanted = _lead.is_wanted or _young_rests
	if not _lead.is_wanted:
		_show_young_lying()
		return
	_young_rests = false
	_move(_young, _young_goal(), GO_TO_REST, delta)


func _take_along(delta: float, place: Vector2, bank: int) -> void:
	var walk := _fen.walk
	var is_asked := walk.is_asked(place, bank)
	if is_asked and not session.journal.has_seen_spirit(SpiritSights.LEAD):
		if _lead.clearness < 0.6:
			return
		session.journal.note_spirit(SpiritSights.LEAD)
		session.save()
		_tell(LEAD_WORDS)
		return
	if walk.is_under_way:
		var was_waiting := walk.is_waiting
		walk.advance(delta, place, bank)
		if walk.is_under_way:
			if walk.is_waiting and not was_waiting:
				_words.clear_of = _way_to(walk.place())
				_words.say(FOLLOW, world.player.position)
			_lead_place = walk.place()
			world._camera.show_too(_body_at(_lead_place))
			_show_along(_lead, walk.walked, not walk.is_waiting)
		elif was_waiting:
			_words.say(COMES_BACK, world.player.position)
		else:
			_land(bank)
		return
	var goal := walk.place() if walk.from == FenWalk.Bank.NEAR or is_asked else FenInside.HOLLOW
	if is_asked and _lead_place == FenInside.HOLLOW:
		_words.say(WANTS_BACK, world.player.position)
	_move(_lead, goal, GO_TO_REST, delta)
	if not is_asked or _lead_place == walk.place():
		walk.advance(delta, place, bank)


## Where she is seen when she stands there.
static func _body_at(place: Vector2) -> Rect2:
	return Rect2(FenInside.at(place), Vector2.ZERO).grow_individual(66, 135, 66, 12)


## From the player to her, for whoever plays by touch: a small window has little room, and the
## words would lie on the moss.
func _way_to(ahead: Vector2) -> Rect2:
	if Prompts.device != Prompts.Device.TOUCH:
		return Rect2()
	return _body_at(ahead).expand(world.player.position)


## The player is on a bank again, and the moss goes under.
func _land(bank: int) -> void:
	if bank != FenWalk.Bank.FAR or _knows(CROSSED):
		return
	session.world_state.set_fact(CROSSED, true)
	session.save()
	_tell(ARRIVED_OVER_THERE)


func _young_goal() -> Vector2:
	var walk := _fen.walk
	if walk.is_under_way:
		var behind := walk.walked - YOUNG_BEHIND * (1.0 if walk.from == FenWalk.Bank.NEAR else -1.0)
		return FenWalk.place_at(behind)
	return FenWalk.WAY[0] + YOUNG_BESIDE if walk.from == FenWalk.Bank.NEAR else FenInside.SMALL_HOLLOW


## One step toward a place. Who has arrived in a hollow lies down.
func _move(spirit: SpiritShape, goal: Vector2, speed: float, delta: float) -> void:
	var from := _lead_place if spirit == _lead else _young_place
	var to := from.move_toward(goal, speed * delta)
	if spirit == _lead:
		_lead_place = to
	else:
		_young_place = to
	if to != from:
		_facing[spirit] = HerdWalk.facing_along(goal - from)
		_show(spirit, _facing[spirit], _stride(spirit))
	elif goal in [FenInside.HOLLOW, FenInside.SMALL_HOLLOW]:
		_show(spirit, "right", LYING)
	else:
		_show(spirit, _facing[spirit], 0)


## Where she is on the way, she looks along it, and back to whoever she waits for.
func _show_along(spirit: SpiritShape, walked: float, is_walking: bool) -> void:
	var sign_value := 1.0 if _fen.walk.from == FenWalk.Bank.NEAR else -1.0
	var ahead := FenWalk.place_at(walked + 4.0 * sign_value) - FenWalk.place_at(walked - 4.0 * sign_value)
	if not is_walking:
		ahead = FenInside.inside(world.player.position) - FenWalk.place_at(walked)
	_facing[spirit] = HerdWalk.facing_along(ahead)
	_show(spirit, _facing[spirit], _stride(spirit) if is_walking else 0)


func _stride(spirit: SpiritShape) -> int:
	return WALK[(int(_seconds * PICTURES_PER_SECOND) + spirit.get_index()) % WALK.size()]


func _show_young_lying() -> void:
	_young_place = YOUNG_LIES
	_show(_young, "left", LYING)


func _show(spirit: SpiritShape, facing: String, column: int) -> void:
	spirit.position = FenInside.at(_lead_place if spirit == _lead else _young_place).snappedf(FenInside.PIXEL)
	spirit.show_picture(column, ROWS[facing], facing == "left")


# --- The moss -----------------------------------------------------------------------


func _move_steps(delta: float) -> void:
	var part := _fen.walk.risen()
	var has_changed := false
	for index in _firm.size():
		var along := index * STEP_GAP
		var is_firm := part.x < part.y and along >= part.x - 1.0 and along <= part.y + 1.0
		var now := move_toward(_firm[index], 1.0 if is_firm else 0.0, STEP_SPEED * delta)
		has_changed = has_changed or now != _firm[index]
		_firm[index] = now
	if has_changed:
		_steps.queue_redraw()
	if _is_bearing != _fen.walk.is_under_way:
		_is_bearing = _fen.walk.is_under_way
		(moss_rose if _is_bearing else moss_sank).emit()


## Each comes up out of the water row by row, with two pale prints on it.
func _draw_steps() -> void:
	var size := Vector2(STEP.get_size())
	for index in _firm.size():
		if _firm[index] == 0.0:
			continue
		var side := 2.0 if index % 2 == 0 else -2.0
		var middle := (FenWalk.place_at(index * STEP_GAP) + Vector2(side, side * 0.5)).round()
		var rows := roundf(size.y * _firm[index])
		var corner := FenInside.at(middle - size / 2.0 + Vector2(0, size.y - rows))
		_steps.draw_texture_rect_region(STEP, Rect2(corner, Vector2(size.x, rows) * FenInside.PIXEL), Rect2(0, 0, size.x, rows))
		if _firm[index] == 1.0:
			for print_place: Vector2 in [Vector2(-3, -2), Vector2(2, -1)]:
				var at := FenInside.at(middle + print_place)
				_steps.draw_rect(Rect2(at, Vector2(1, 2) * FenInside.PIXEL), PRINT)
				_steps.draw_rect(Rect2(at + Vector2(2 * FenInside.PIXEL, 0), Vector2(1, 2) * FenInside.PIXEL), PRINT)


func _read_stone() -> void:
	var lines := PackedStringArray([STONE_AGAIN])
	if not _knows(STONE_READ):
		session.world_state.set_fact(STONE_READ, true)
		session.save()
		lines = STONE_LINES.duplicate()
		lines.append(STONE_AFTER[PathDecision.made(session.world_state)])
		if _knows(LAST_IN_THE_ROW):
			lines.append(LAST_IS_CUT_HERE)
	_tell(lines)


# --- In and out -------------------------------------------------------------------


func _go(place: Vector2, facing: String) -> void:
	_is_fading = true
	_words.be_quiet()
	_count_words.be_quiet()
	_familiar.call_back(self)
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	await _fade_to(1.0).finished
	world.player.position = place
	world.player.face(facing)
	_is_inside = FenInside.has_place(place)
	_arrange()
	_is_fading = false
	_fade_to(0.0)
	if _is_inside and not _knows(FOUND):
		session.world_state.set_fact(FOUND, true)
		session.save()
		_tell(ARRIVED if _ampust() != null else ARRIVED_AS_A_STRANGER)
	if _is_inside:
		# It is no creature of the wild, so the field notes do not find it.
		session.journal.note_sighted(SPECIES)


## Another feature may move the player away at any time.
func _fit_to_place() -> void:
	var is_inside := FenInside.has_place(world.player.position)
	if is_inside == _is_inside or _is_fading:
		return
	_is_inside = is_inside
	if is_inside or ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		_arrange()


## What is different in here: the camera, where the player can walk, and the creatures
## outside, which rest.
func _arrange() -> void:
	world.player.indoor_limits = _fen.limit_step if _is_inside else Callable()
	world._wild.set_physics_process(not _is_inside)
	_begin_anew()
	var view := _outside_view
	if _is_inside:
		view = Rect2i(FenInside.at(FenInside.VIEW.position), FenInside.VIEW.size * FenInside.PIXEL)
	var camera := world._camera
	camera.limit_left = view.position.x
	camera.limit_top = view.position.y
	camera.limit_right = view.end.x
	camera.limit_bottom = view.end.y
	camera.reset_smoothing()


## How everything is when somebody comes: she stands on the near bank, and no moss bears.
func _begin_anew() -> void:
	_fen.walk.begin_anew(FenWalk.Bank.NEAR)
	_lead_place = _fen.walk.place()
	_facing[_lead] = "left"
	_young_place = YOUNG_LIES
	_young_rests = false
	_still = 0.0
	for spirit: SpiritShape in [_lead, _young]:
		# In this order nobody hears them go who has just left.
		spirit.show_as_clear(0.0)
		spirit.is_wanted = false
	_firm.fill(0.0)
	_is_bearing = false
	_steps.queue_redraw()
	_words.be_quiet()
	_count_words.be_quiet()
	_seat_counter()


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade


func _tell(lines: PackedStringArray) -> void:
	var friend := _ampust()
	var called := friend.nickname if friend != null else "the Ampust"
	dialogue.say("", Array(lines).map(func(line: String) -> String:
		var told := line.replace("{name}", session.familiar.called()).replace("{friend}", called)
		return told[0].to_upper() + told.substr(1)
	))
