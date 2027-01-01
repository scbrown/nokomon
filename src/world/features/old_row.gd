extends WorldFeature
## The old row on the lower path in Fernwood, for whoever has understood the pictures that
## Drovewyrm shows: early in the morning, somebody has to go ahead from its bed. RowWalk
## holds the rules, and says who comes along behind; this draws them and says little.

## They come along behind the player, and the last one is too far behind.
signal set_out
signal fell_behind

const Drove := preload("res://src/world/features/drove.gd")

## Whoever was so near to the bed and then goes west has set out.
const AT_BED := 150.0
const SETS_OUT := 90.0
const HOP_SECONDS := 0.3
const FADE_SECONDS := 1.2
const LINE_SECONDS := 3.0

const COMES := "Somebody is walking behind you. More than one."
const COMES_ALONE := "Somebody is walking behind you, without any hurry."
const FALLS_BEHIND := "The last one is far behind."
const AT_END := "Here the tracks end. Stand still until the last one is here."
const GO_PAST := "They go past you, one behind the other."
const LOST := "Nobody is behind you any more. They have gone home."
## At any other time the picture was a different one.
const NOT_NOW: Dictionary[WorldClock.Part, String] = {
	WorldClock.Part.MORNING: "The sun stands high. In the picture it was low.",
	WorldClock.Part.EVENING: "The sun is low, but you walk towards it. In the picture it was behind you.",
	WorldClock.Part.NIGHT: "It is dark, and nobody comes.",
}
const DONE_FIRST := "They have gone past you, one behind the other, and nobody had to hurry."
const DONE_GAP := "Between two of them there was a gap, as wide as a young one with its mother. They have all kept it."
const DONE_YOUNG := "One of them had long legs and no antlers yet. It must have stayed behind when the herd went on, to walk with these."
const DONE_ALONE := "Nobody else has come. It has walked last all the same, behind you."
const DONE_LAST := "{old} is the last. It looks back along the path once, and there is nobody left on it."

## The familiar goes here meanwhile, ahead of the player and out of the row.
const AHEAD := Vector2(-60, 3)

var _drove: WorldFeature
var _familiar: WorldFeature
var _walk: RowWalk
var _walkers: Array[Node2D] = []
var _before: Array[Vector2] = []
var _words := WorldWords.new()
var _is_at_bed := false
var _seconds := 0.0
var _fading := 0.0


func setup() -> void:
	y_sort_enabled = true
	_drove = world.get_node("Drove")
	_familiar = world.get_node("Familiar")
	add_child(_words)


func _physics_process(delta: float) -> void:
	if not world.player.input_enabled:
		return
	_words.pass_time(delta)
	if _fading > 0.0:
		_fade(delta)
	elif _walk != null:
		_go_on(delta)
	elif _knows_how():
		_wait_for_start()


## The pictures have been seen, and it is a friend who can come along.
func _knows_how() -> bool:
	var facts := session.world_state
	return OldTalk.is_friend(OldTalk.DROVEWYRM, facts) and &"stones" in OldTalk.heard(OldTalk.DROVEWYRM, facts)


func _wait_for_start() -> void:
	var place := world.player.position
	if place.distance_to(RowWalk.HOME) <= AT_BED and place.x > RowWalk.HOME.x - SETS_OUT:
		_is_at_bed = true
		return
	if not _is_at_bed:
		return
	_is_at_bed = false
	if place.x > RowWalk.HOME.x - SETS_OUT or place.distance_to(RowWalk.HOME) > 2.0 * AT_BED:
		return
	if RowWalk.is_time(session.clock):
		_begin()
	elif not _drove._is_shown:
		_say(NOT_NOW[session.clock.part()])


func _begin() -> void:
	_walk = RowWalk.new(RowWalk.who_comes(session))
	_seconds = 0.0
	for index in _walk.row.size():
		var walker := _walker(_walk.row[index])
		_set_opacity(walker, 0.0)
		add_child(walker)
		_walkers.append(walker)
		_before.append(_walk.place_of(index))
	_show_walkers()
	set_out.emit()
	_say(COMES_ALONE if RowWalk.picture(session) == &"row_none" else COMES)


## An empty place in the row is a node that draws nothing.
func _walker(who: StringName) -> Node2D:
	match who:
		RowWalk.NOBODY:
			return Node2D.new()
		RowWalk.YOUNG:
			return HerdAnimal.new()
	var creature := VisibleCreature.new()
	var species := ContentCatalog.creature(who)
	creature.creature_name = species.species_name
	creature.creature_texture = species.battle_texture
	# Nobody can meet it here.
	creature.monitoring = false
	return creature


func _go_on(delta: float) -> void:
	_seconds += delta
	var player := world.player
	var was_far := _walk.is_far
	var phase := _walk.phase
	_walk.advance(delta, player.position, player.velocity == Vector2.ZERO)
	_show_walkers()
	_familiar.send_to(self, player.position + AHEAD, "idle_right" if _walk.phase == RowWalk.Phase.PASSES else "idle_left")
	if _walk.is_far and not was_far:
		_say(FALLS_BEHIND)
		fell_behind.emit()
	elif phase == RowWalk.Phase.WALKS and _walk.phase == RowWalk.Phase.PASSES:
		_say(GO_PAST if _walk.row.size() > 1 else AT_END)
	elif _walk.phase == RowWalk.Phase.WALKS and RowWalk.END.has_point(player.position):
		_say(AT_END, 0.3)
	if _walk.phase == RowWalk.Phase.LOST:
		_say(LOST)
		_fading = FADE_SECONDS
	elif _walk.phase == RowWalk.Phase.DONE:
		_finish()


func _show_walkers() -> void:
	for index in _walkers.size():
		var place := _walk.place_of(index)
		var walker := _walkers[index]
		var is_walking := not place.is_equal_approx(_before[index])
		var facing := HerdWalk.facing_along(place - _before[index]) if is_walking else "left"
		_before[index] = place
		if walker is HerdAnimal:
			var step := HerdWalk.Step.new()
			step.is_there = true
			step.is_walking = is_walking
			step.facing = facing
			walker.show_step(step, place, true, session.clock)
		elif walker is VisibleCreature:
			walker.position = place.round() - Vector2(0, VisibleCreature.GROUND)
			var hops := is_walking and fmod(_seconds + index * 0.11, HOP_SECONDS) > HOP_SECONDS / 2.0
			# Its belly never leaves the ground.
			walker._pose(false, Vector2i(0, -1 if hops and _walk.row[index] != OldTalk.DROVEWYRM else 0), 1 if is_walking else 0)
		_set_opacity(walker, _walk.opacity_of(index))


## SeeThrough sets the `modulate` of a creature that hides the player, so the row leaves that
## alone and sets `self_modulate`.
func _set_opacity(walker: Node2D, opacity: float) -> void:
	if walker is VisibleCreature:
		walker.self_modulate.a = opacity
	else:
		walker.modulate.a = opacity


func _opacity(walker: Node2D) -> float:
	return walker.self_modulate.a if walker is VisibleCreature else walker.modulate.a


func _finish() -> void:
	_words.be_quiet()
	var row := _walk.row
	var lines: PackedStringArray = []
	if RowWalk.picture(session) == &"row_none":
		lines.append(DONE_ALONE)
	else:
		lines.append(DONE_FIRST)
		if RowWalk.NOBODY in row:
			lines.append(DONE_GAP)
		elif RowWalk.YOUNG in row:
			lines.append(DONE_YOUNG)
	var friend := ContentCatalog.creature(OldTalk.DROVEWYRM).species_name
	for creature in session.friends():
		if creature.definition.id == OldTalk.DROVEWYRM:
			friend = creature.called()
	lines.append(DONE_LAST.replace("{old}", friend))
	_fading = FADE_SECONDS
	session.world_state.set_fact(RowWalk.WALKED, true)
	session.save()
	dialogue.say("", lines)


func _fade(delta: float) -> void:
	_familiar.call_back(self)
	_fading -= delta
	for walker in _walkers:
		_set_opacity(walker, minf(_opacity(walker), maxf(0.0, _fading / FADE_SECONDS)))
	if _fading > 0.0:
		return
	for walker in _walkers:
		walker.queue_free()
	_walkers.clear()
	_before.clear()
	_walk = null


func _say(line: String, seconds := LINE_SECONDS) -> void:
	_words.say(line, world.player.position, seconds)
