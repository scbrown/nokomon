extends WorldFeature
## A familiar that has learned it puts its nose down as soon as the player stands still
## beside a track. It takes the freshest one and goes ahead, from print to print. When
## the player falls behind it waits and looks back. There is no arrow and no mark on any
## map: the animal shows the way. TrackLog decides what can still be smelled.

## The nose has found something.
signal started

const Footprints := preload("res://src/world/features/footprints.gd")
const Shelter := preload("res://src/world/features/shelter.gd")
const FamiliarFeature := preload("res://src/world/features/familiar.gd")

## Seconds of standing still before it looks for something, and how far it smells.
const CALM_SECONDS := 1.0
const REACH := 110.0
## It waits when the player is so far behind, goes on when they are this near again, and
## comes back when they have gone elsewhere.
const WAIT := 150.0
const GO_ON := 100.0
const LOST := 330.0
## Whoever is this near needs no nose to be found.
const IN_VIEW := 220.0

## The end of a track.
const ENDS: Dictionary[String, String] = {
	"here": "The track ends here.",
	"rain": "The rain has washed the track away.",
	"old": "The scent is gone. The track was too old.",
}

var _familiar: WorldFeature
var _log: TrackLog
var _words := WorldWords.new()
## Where its nose is, or null.
var _track: TrackLog.Track
var _waits := false
var _still := 0.0
## After one way, the player has to walk before the next.
var _has_walked := false


func setup() -> void:
	_familiar = world.get_node("Familiar")
	_log = world.get_node("Footprints").track_log
	# The familiar goes ahead below as well as above, and it is what shows the way.
	_words.stays_above = true
	add_child(_words)


func is_following() -> bool:
	return _track != null


func _physics_process(delta: float) -> void:
	if not world.player.input_enabled:
		return
	_words.pass_time(delta)
	if _track != null:
		_go_on()
		return
	if world.player.velocity.is_zero_approx():
		_still += delta
	else:
		_still = 0.0
		_has_walked = session.familiar.follows_tracks()
	if _has_walked and _still >= CALM_SECONDS and _may_look_here():
		_begin()


## Not among the ferns, nor while a snag is coming out of the pool: standing still means
## something else there.
func _may_look_here() -> bool:
	var place := world.player.position
	return (
		Footprints.FOREST.has_point(place) and not FamiliarFeature.FERNS.has_point(place)
		and not world.get_node("Pool")._working
	)


func _begin() -> void:
	var now := TrackLog.time_of(session.clock)
	var found := _log.freshest(world.player.position, REACH, now, _in_view())
	if found == null or not _familiar.send_to(self, found.place, _sniffing(found), "sniff"):
		return
	_track = found
	_waits = false
	_has_walked = false
	_say("%s has a scent. Go after it." % session.familiar.called())
	started.emit()


## The player themselves, and everybody whom they can see from here.
func _in_view() -> Array[StringName]:
	var makers: Array[StringName] = [Footprints.PLAYER]
	for creature in world._creatures:
		if not creature.is_away and creature.feet().distance_to(world.player.position) <= IN_VIEW:
			makers.append(creature.spawn.id)
	return makers


func _go_on() -> void:
	var companion: Node2D = _familiar.companion
	var away := companion.position.distance_to(world.player.position)
	# Whoever is put somewhere else has the familiar with them at once.
	if away > LOST or _familiar._sender != self:
		_stop("%s comes back to you." % session.familiar.called())
		return
	var now := TrackLog.time_of(session.clock)
	if TrackLog.freshness(_track, now) == 0.0:
		var is_wet := TrackLog.rained(_track.made, now) > 0.0
		_stop(ENDS.rain if is_wet else ENDS.old)
		return
	if _waits and away > GO_ON:
		return
	if away > WAIT:
		_waits = true
		_familiar.send_to(self, companion.position, "idle_" + _toward(world.player.position - companion.position))
		return
	_waits = false
	if not _familiar.send_to(self, _track.place, _sniffing(_track), "sniff"):
		_stop("")
		return
	if _familiar.is_there(self):
		var next := _log.after(_track, now)
		if next != null:
			_track = next
		else:
			_arrive()


func _arrive() -> void:
	if _track.maker == Shelter.SPAWN and _track.place.distance_to(Shelter.DOOR) < REACH:
		_stop("")
		world.get_node("Shelter").show_way()
		return
	for creature in world._creatures:
		if creature.spawn.id == _track.maker and not creature.is_away:
			if creature.feet().distance_to(_familiar.companion.position) <= IN_VIEW:
				_stop("%s lifts its nose. There it is." % session.familiar.called())
				return
	_stop(ENDS.here)


func _stop(words: String) -> void:
	_track = null
	_still = 0.0
	_has_walked = false
	_familiar.call_back(self)
	if words.is_empty():
		_words.be_quiet()
	else:
		_words.tell(words, world.player.position)


## Its nose points where the creature went.
func _sniffing(track: TrackLog.Track) -> String:
	return "sniff_" + ["up", "right", "down", "left"][track.quarter]


static func _toward(way: Vector2) -> String:
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"


func _say(line: String) -> void:
	_words.say(line, world.player.position)
