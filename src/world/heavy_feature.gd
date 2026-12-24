class_name HeavyFeature
extends WorldFeature
## Something heavy that the player and the familiar can move together, once it has learned
## to. The familiar runs to it by itself and leans on it when the player does. What the thing
## is, what it says and what becomes of it is up to the feature.

## Somebody leans on it, and it does not move.
signal held

## The familiar runs ahead from here, and comes back when the player is farther off.
const NEAR := 150.0
const FAR := 220.0
## What it does while both lean, in source pixels and in seconds.
const ROCK_SECONDS := 0.24
const DOTS := 3
## How far off the edge it stands: it is longer than it is wide.
const OFF_LONG := 27.0
const OFF_WIDE := 6.0

## Set it in _init(), because everybody is asked what they block before all are set up.
var thing: HeavyThing
## A free place beside it, for whoever closed the game where it lies now. Set it there, too.
var beside: Vector2
var _familiar: WorldFeature
var _words := WorldWords.new()
## The familiar has been sent here.
var _is_sent := false
## On which side of the player it leans, -1 or 1, so that both can be seen.
var _side := 1.0
## While something is being told or falls, the key does nothing else.
var _busy := false


## Call this at the end of setup().
func begin() -> void:
	_familiar = world.get_node("Familiar")
	add_child(_words)


## It was not there in a game from before, so somebody may have stood in its place.
func wakes_at(place: Vector2) -> Vector2:
	return beside if blocks(place) else place


## True once it is out of the way for good.
func is_moved() -> bool:
	return false


## Whether the familiar should come and lean on it now.
func is_wanted() -> bool:
	return session.familiar.moves_things()


## Where the familiar leans, counted from the middle of the thing across the way.
func aside() -> float:
	return _side * thing.radii.y * 0.7


## It has given way. Keep that, save, and show it.
func give_way() -> void:
	pass


## It moves a little while somebody leans on it. `pixels` is 0 or 1.
func rock(_pixels: int) -> void:
	pass


func _physics_process(delta: float) -> void:
	if world.player.input_enabled:
		_words.pass_time(delta)
		if not is_moved() and not _busy:
			_lean(delta)


func _lean(delta: float) -> void:
	var player := world.player
	var away := player.position.distance_to(thing.place)
	var pushes := thing.is_pushed(player.position, player.velocity)
	if not is_wanted() or away > (FAR if _is_sent else NEAR):
		_let_go()
		_feel(delta, pushes)
		return
	if not _is_sent:
		_side = -1.0 if player.position.y > thing.place.y + thing.middle.y else 1.0
	if pushes:
		_familiar.hurry_to(self)
	var is_ready: bool = _familiar.is_there(self)
	var pose := thing.pose() if pushes and is_ready else thing.pose().replace("push", "idle")
	_is_sent = _familiar.send_to(self, thing.beside(aside(), OFF_LONG if thing.way.y == 0.0 else OFF_WIDE), pose)
	var together: bool = pushes and _is_sent and is_ready
	_feel(delta, pushes and not together)
	var gives := thing.lean(delta, together)
	rock(int(thing.leaned / ROCK_SECONDS) % 2 if together else 0)
	if gives:
		_familiar.call_back(self)
		_is_sent = false
		_words.be_quiet()
		give_way()
	elif together:
		_words.say("Together" + ".".repeat(1 + int(thing.leaned * 2.0) % DOTS), player.position, 0.3)
	elif _is_sent and is_ready:
		_words.say("%s has put its shoulder to it. Lean on it, too." % session.familiar.called(), player.position, 0.3)


func _feel(delta: float, in_vain: bool) -> void:
	if thing.holds(delta, in_vain):
		held.emit()


func _let_go() -> void:
	if _is_sent:
		_familiar.call_back(self)
	_is_sent = false
	if thing.leaned > 0.0:
		thing.leaned = 0.0
		rock(0)


func tell(speaker: String, lines: PackedStringArray) -> void:
	_busy = true
	await dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))
	_busy = false
