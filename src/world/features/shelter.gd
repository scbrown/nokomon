extends WorldFeature
## Kilnvole's way home and the place where it sleeps by day. Before every morning it
## walks from the edge of the Hollow to a gap in the south thicket, and its tracks lie
## there until they are too old or the rain comes. Nobody sees the gap, but a familiar
## that follows the tracks to their end goes through it.
##
## Whoever goes in with pauses sees Kilnvole asleep and is let alone with it: nobody
## battles here. Whoever runs finds a warm, empty nest. GladeInside knows the clearing.

## Somebody has gone through the leaves, or something behind them has fled.
signal rustled

const Footprints := preload("res://src/world/features/footprints.gd")
const SPAWN := &"kilnvole_night"
const SPECIES := &"kilnvole"
## World facts: the way in is known; the small ones have been seen there.
const OPEN := &"shelter_open"
const WATCHED := &"shelter_watched"

## The way home, and when it sets out and arrives, in seconds of the day.
const ROUTE: PackedVector2Array = [
	Vector2(1860, 500), Vector2(1869, 690), Vector2(1863, 840), Vector2(1800, 909),
	Vector2(1650, 921), Vector2(1548, 921), Vector2(1530, 945),
]
const LEAVES := 745.0
const ARRIVES := 777.0

const BUSH := Vector2(1530, 987)
const DOOR := GladeInside.DOOR
## Whoever walks down here goes in.
const DOORWAY := Rect2(1500, 933, 60, 27)
const REACH := 75.0
## In the dark of the gap. The player comes from above and would be under a higher one.
const MARK := Vector2(0, 21)
const FADE_SECONDS := 0.18

## How loud the player is, from 0 to 1. Standing still, it gets quiet again.
const QUICK := 120.0
const LOUD_AFTER := 1.1
const QUIET_AFTER := 1.4
## From here on an ear moves.
const UNEASY := 0.45
## An empty nest stays empty for so long.
const GONE_SECONDS := 90.0

## In source pixels: from so near, standing still, one can watch it.
const WATCH_REACH := 92.0
const NOTED_AFTER := 2.0
## When each of the small ones comes, and when all is told.
const SMALL_AFTER: Array[float] = [4.0, 8.0]
const SMALL: Array[StringName] = [&"cindervole", &"mossling"]
const SMALL_SPEED := 26.0
const ALL_AFTER := 13.0

const WAY_FOUND: PackedStringArray = [
	"The prints end before the bushes. {name} pushes its head between the leaves, and then all of itself.",
	"There is a way through here, worn smooth by heavy feet. From the path nobody would see it.",
]
const ASLEEP: PackedStringArray = [
	"Behind the leaves it smells of old smoke. Somebody breathes here, slowly and very deep.",
	"{name} sets down one paw, and waits. Then the next. Every step is loud here, so stop in between.",
]
const ALL_SEEN: PackedStringArray = [
	"All night it wanders along the edge of the dark, and by day it is a warm wall for whoever is small.",
	"None of them has heard you. {name} does not make a sound either.",
]

var _glade: GladeInside
var _bush: Sprite2D
var _gap: Sprite2D
var _familiar: WorldFeature
var _log: TrackLog
var _walker: VisibleCreature
## The walker's own behavior while it goes home, otherwise null.
var _own_rules: CreatureBehavior
var _laid_day := 0
var _sleeper: VisibleCreature
var _sleeper_sign: CreatureSign
var _small: Array[VisibleCreature] = []
var _words := WorldWords.new()
var _shade: ColorRect
var _outside_view: Rect2i
var _is_inside := false
var _is_fading := false
var _is_asleep := false
var _noise := 0.0
var _watched := 0.0
var _gone_until := -INF


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	_log = world.get_node("Footprints").track_log
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_walker = creature
	_bush = WorldArt.stand(self, WorldScenery.picture("shrub_berry"), BUSH)
	_gap = WorldArt.stand(self, WorldScenery.picture("shrub_parted"), BUSH)
	# Whoever stands in the gap is in front of it.
	_gap.z_index = WorldScenery.FLAT_Z
	_show_bush()
	_glade = GladeInside.new()
	_glade.name = "Glade"
	add_child(_glade)
	_sleeper = _add_creature(SPECIES, GladeInside.SLEEPER)
	_sleeper_sign = CreatureSign.new()
	_sleeper_sign.position = Vector2(0, -81)
	_sleeper_sign.z_index = 2
	_sleeper.add_child(_sleeper_sign)
	for index in SMALL.size():
		_small.append(_add_creature(SMALL[index], GladeInside.SMALL_FROM[index]))
	_words.stays_above = true
	add_child(_words)
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(GladeInside.SHADE, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	var camera := world._camera
	_outside_view = Rect2i(
		camera.limit_left, camera.limit_top,
		camera.limit_right - camera.limit_left, camera.limit_bottom - camera.limit_top
	)
	# As with the den, a saved game continues outside.
	session.saving.connect(func() -> void:
		if GladeInside.has_place(world.player.position):
			session.player_position = DOOR
	)
	_lay_tracks()


## Over the way through, on both sides of it.
func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading:
		return NOBODY
	if GladeInside.has_place(player_position):
		return GladeInside.at(GladeInside.MARK) if GladeInside.is_in(player_position, GladeInside.MAT) else NOBODY
	return DOOR + MARK if _is_open() and player_position.distance_to(DOOR) <= REACH else NOBODY


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	if mark_over(player_position) == NOBODY:
		return false
	if GladeInside.has_place(player_position):
		_go(DOOR, "up")
		return true
	_go(GladeInside.at(GladeInside.BY_WAY_IN), "down")
	return true


## The familiar has come to the end of the tracks.
func show_way() -> void:
	if _is_open():
		_words.say("The prints go in between the leaves.", world.player.position)
		return
	session.world_state.set_fact(OPEN, true)
	session.save()
	_show_bush()
	rustled.emit()
	_tell(session.familiar.called(), WAY_FOUND)


func _physics_process(delta: float) -> void:
	_fit_to_place()
	var player := world.player
	if _is_fading or not player.input_enabled:
		return
	_words.pass_time(delta)
	if _laid_day != session.clock.day:
		_lay_tracks()
	if _is_inside:
		_be_quiet(delta)
		if GladeInside.is_in(player.position, GladeInside.MAT) and player.velocity.y < 0.0:
			_go(DOOR, "up")
		return
	_walk_home()
	if _is_open() and DOORWAY.has_point(player.position) and player.velocity.normalized().y > 0.8:
		_go(GladeInside.at(GladeInside.BY_WAY_IN), "down")


# --- The way home -------------------------------------------------------------


## The tracks of the night before this morning and of the coming one. They follow from
## the day alone, so they are there after a sleep and in a loaded game.
func _lay_tracks() -> void:
	_laid_day = session.clock.day
	_log.forget(SPAWN)
	var kind := ContentCatalog.creature(SPECIES).track
	var speed := TrackLog.length_of(ROUTE) / (ARRIVES - LEAVES)
	for day in [_laid_day - 2, _laid_day - 1]:
		_log.lay(SPAWN, kind, ROUTE, day * WorldClock.DAY_SECONDS + LEAVES, speed)


## Whoever is still up then sees it go, step by step on the same way.
func _walk_home() -> void:
	var seconds := session.clock.seconds
	if _own_rules != null:
		if _walker.is_away or seconds < LEAVES:
			_give_back()
			return
		(_walker.behavior_rules as HomewardBehavior).due = _place_at(seconds)
		if seconds >= ARRIVES:
			_give_back()
			_walker.leave(WorldClock.DAY_SECONDS - ARRIVES)
	elif seconds >= LEAVES and seconds < ARRIVES and not _walker.is_away and not world._wild._in_encounter:
		if _walker.behavior_rules.state in [CreatureBehavior.State.WANDER, CreatureBehavior.State.REST]:
			_own_rules = _walker.behavior_rules
			_walker.behavior_rules = HomewardBehavior.new(_whole_way(), _place_at(seconds))


func _give_back() -> void:
	_walker.behavior_rules = _own_rules
	_walker.behavior_rules.reset()
	_own_rules = null


static func _place_at(seconds: float) -> Vector2:
	var part := clampf((seconds - LEAVES) / (ARRIVES - LEAVES), 0.0, 1.0)
	return TrackLog.along(ROUTE, part * TrackLog.length_of(ROUTE))


func _whole_way() -> Rect2:
	var area: Rect2 = _own_rules.home
	for place in ROUTE:
		area = area.expand(place)
	return area


# --- In the clearing ----------------------------------------------------------


## What becomes of somebody's steps in here.
func _be_quiet(delta: float) -> void:
	var player := world.player
	var speed := player.velocity.length()
	if not _is_asleep:
		_fade(_sleeper, false, delta)
		for creature in _small:
			_fade(creature, false, delta)
		return
	_fade(_sleeper, true, delta)
	if session.clock.is_night():
		_leave_nest("It gets up, shakes off the ash and goes out into the night.")
		return
	if speed > QUICK:
		_noise += delta / LOUD_AFTER * speed / player.movement_speed
	else:
		_noise = maxf(0.0, _noise - delta / QUIET_AFTER)
	if _noise >= 1.0:
		_gone_until = TrackLog.time_of(session.clock) + GONE_SECONDS
		_leave_nest("Too loud. It is gone, and the ash is still warm.")
		rustled.emit()
		return
	var is_uneasy := _noise >= UNEASY
	_sleeper_sign.show_state(CreatureBehavior.State.WATCH if is_uneasy else CreatureBehavior.State.SLEEP, 0.0)
	if is_uneasy:
		# It stands still where it is, and looks at the player.
		_familiar.send_to(self, _familiar.companion.position, "idle_down")
		_words.say("An ear moves. Stand still.", player.position, 0.8)
	elif _noise < UNEASY / 2:
		_familiar.call_back(self)
	if speed == 0.0 and player.position.distance_to(_sleeper.feet()) <= WATCH_REACH * GladeInside.PIXEL:
		_watch(delta)
	_bring_small(delta)


func _watch(delta: float) -> void:
	var before := _watched
	_watched += delta
	if before < NOTED_AFTER and _watched >= NOTED_AFTER:
		session.journal.note_seen(SPECIES, "shelter")
		session.journal.note_met(SPECIES, "asleep")
		session.journal.note_watched(SPECIES)
		session.journal.note_sheltered(SPECIES)
		session.save()
	if before < ALL_AFTER and _watched >= ALL_AFTER and not session.world_state.get_fact(WATCHED):
		session.world_state.set_fact(WATCHED, true)
		session.save()
		_tell("", ALL_SEEN)


## Small ones come out of the trees to sleep against it, while it is quiet.
func _bring_small(delta: float) -> void:
	for index in _small.size():
		var creature := _small[index]
		var has_come := _watched >= SMALL_AFTER[index]
		_fade(creature, has_come, delta)
		if not has_come:
			continue
		var goal := GladeInside.at(GladeInside.SMALL_PLACES[index])
		var from := creature.feet()
		var to := from.move_toward(goal, SMALL_SPEED * GladeInside.PIXEL * delta)
		if to == from:
			creature._show_asleep(true)
			creature._pose(index == 0, Vector2i.ZERO, 0)
			continue
		creature.position = to - Vector2(0, VisibleCreature.GROUND)
		creature._pose(to.x > from.x, Vector2i(0, -int(fmod(_watched, 0.3) > 0.15)), 1)


func _leave_nest(words: String) -> void:
	_is_asleep = false
	_familiar.call_back(self)
	_sleeper_sign.show_state(CreatureBehavior.State.WANDER, 0.0)
	_words.say(words, world.player.position, 4.0)


## How everything is when somebody comes in.
func _arrange_sleepers() -> void:
	_noise = 0.0
	_watched = 0.0
	_is_asleep = not session.clock.is_night() and TrackLog.time_of(session.clock) >= _gone_until
	_sleeper._show_asleep(true)
	_sleeper_sign.show_state(CreatureBehavior.State.SLEEP if _is_asleep else CreatureBehavior.State.WANDER, 0.0)
	_sleeper.self_modulate.a = float(_is_asleep)
	_sleeper.visible = _is_asleep
	for index in _small.size():
		var creature := _small[index]
		creature._show_asleep(false)
		creature.position = GladeInside.at(GladeInside.SMALL_FROM[index]) - Vector2(0, VisibleCreature.GROUND)
		creature.self_modulate.a = 0.0
		creature.hide()


static func _fade(creature: VisibleCreature, is_there: bool, delta: float) -> void:
	var alpha := move_toward(creature.self_modulate.a, float(is_there), 2.0 * delta)
	if alpha != creature.self_modulate.a:
		creature.self_modulate.a = alpha
		creature.visible = alpha > 0.0


func _add_creature(species: StringName, place: Vector2) -> VisibleCreature:
	var creature := VisibleCreature.new()
	var definition := ContentCatalog.creature(species)
	creature.creature_name = definition.species_name
	creature.creature_texture = definition.battle_texture
	# Nobody battles here.
	creature.monitoring = false
	creature.position = GladeInside.at(place) - Vector2(0, VisibleCreature.GROUND)
	creature.hide()
	_glade.add_child(creature)
	return creature


# --- In and out ---------------------------------------------------------------


func _go(place: Vector2, facing: String) -> void:
	_is_fading = true
	_familiar.call_back(self)
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	rustled.emit()
	await _fade_to(1.0).finished
	world.player.position = place
	world.player.face(facing)
	_is_inside = GladeInside.has_place(place)
	_arrange()
	_is_fading = false
	_fade_to(0.0)
	if not _is_inside:
		return
	if not _is_asleep:
		var is_night := session.clock.is_night()
		_words.say("The ash is warm. Whoever sleeps here is out at night." if is_night else "Nobody is here. The ash is still warm.", place, 4.0)
	elif not session.journal.has_sheltered(SPECIES):
		_tell("", ASLEEP)


## Another feature may move the player away at any time.
func _fit_to_place() -> void:
	var is_inside := GladeInside.has_place(world.player.position)
	if is_inside == _is_inside:
		return
	_is_inside = is_inside
	if is_inside or ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		_arrange()


## What is different in here: the camera, where the player can walk, and the creatures
## outside, which rest.
func _arrange() -> void:
	world.player.indoor_limits = _glade.limit_step if _is_inside else Callable()
	world._wild.set_physics_process(not _is_inside)
	var view := _outside_view
	if _is_inside:
		view = Rect2i(GladeInside.at(GladeInside.VIEW.position), GladeInside.VIEW.size * GladeInside.PIXEL)
		_arrange_sleepers()
	var camera := world._camera
	camera.limit_left = view.position.x
	camera.limit_top = view.position.y
	camera.limit_right = view.end.x
	camera.limit_bottom = view.end.y
	camera.reset_smoothing()


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade


func _show_bush() -> void:
	_bush.visible = not _is_open()
	_gap.visible = _is_open()


func _is_open() -> bool:
	return session.world_state.get_fact(OPEN) == true


func _tell(speaker: String, lines: PackedStringArray) -> void:
	dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))
