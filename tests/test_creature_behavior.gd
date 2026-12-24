extends SceneTree
## The rules of the three behaviors alone, at sixty steps in a second.

const State := CreatureBehavior.State
const Event := CreatureBehavior.Event
const STEP := 1.0 / 60.0
const HOME := Rect2(0, 0, 600, 600)
const MIDDLE := Vector2(300, 300)
const FAR := Vector2(3000, 3000)

var failures := 0
var place: Vector2
var player: CreatureBehavior.PlayerView


func _init() -> void:
	_test_wander()
	_test_curious()
	_test_wary()
	_test_warning()
	_test_charge()
	_test_hunt_ends()
	print("creature behavior: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_wander() -> void:
	var walks: Array[Vector2] = []
	for repeat in 2:
		var rules := CuriousBehavior.new(HOME, 7)
		_start(FAR)
		var walked := 0.0
		var resting := 0
		for step in 1800:
			var before := place
			_run(rules, STEP)
			walked += before.distance_to(place)
			resting += int(before == place)
		_expect(rules.state == State.WANDER, "alone it wanders")
		_expect(walked > 100 and resting > 300, "a little: %d units, %d steps of rest" % [walked, resting])
		walks.append(place)
	_expect(walks[0] == walks[1], "the same seed walks the same way")


func _test_curious() -> void:
	var rules := CuriousBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(250, 0))
	_run(rules, STEP)
	_expect(rules.state == State.NOTICE, "it notices the player")
	_run(rules, 3.0)
	_expect(rules.state == State.WAIT, "it comes over and waits")
	_expect(place.distance_to(player.place) <= CuriousBehavior.WAIT_DISTANCE + 1, "near them: %s" % place)
	player.place = MIDDLE + Vector2(120, 150)
	_run(rules, 3.0)
	_expect(rules.state == State.WAIT and place.distance_to(player.place) < 70, "it follows a player who goes on")
	player.place = FAR
	_run(rules, STEP)
	_expect(rules.state == State.WANDER, "it lets a player go")

	# Somebody stands between the two of them.
	rules = CuriousBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(250, 0))
	for step in 300:
		var next := place + rules.step(STEP, place, player) * STEP
		place = next if next.x < MIDDLE.x + 170 else place
	_expect(rules.state == State.WAIT, "it waits as near as it can come: %s" % place)


func _test_wary() -> void:
	# Coming closer without a stop.
	var rules := WaryBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(250, 0))
	player.still_seconds = 0.0
	_run(rules, 2.0)
	_expect(rules.state == State.WATCH and place == MIDDLE, "it watches")
	player.place = MIDDLE + Vector2(150, 0)
	_run(rules, 2 * STEP)
	_expect(rules.state == State.FLEE and not rules.can_be_met(), "it runs from a player who comes close")
	var seconds := _run_until(rules, func() -> bool: return rules.event == Event.LEFT)
	_expect(seconds < 2.0 and rules.opacity() == 0.0, "and slips away")
	_expect(place.distance_to(player.place) > 250, "far from the player: %s" % place)

	# In a corner it runs along the edge.
	rules = WaryBehavior.new(HOME, 1)
	_start(Vector2(130, 100))
	place = Vector2(0, 100)
	player.still_seconds = 0.0
	_run(rules, 1.0)
	_expect(place.distance_to(player.place) > 200, "it is not caught at the edge: %s" % place)

	# Standing still for a moment.
	rules = WaryBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(200, 0))
	player.still_seconds = 5.0
	_run(rules, 0.5)
	_expect(rules.state == State.WATCH, "half a second is too short")
	_run(rules, 0.7)
	_expect(rules.state == State.SETTLED, "it trusts a player who stands still")
	player.still_seconds = 0.0
	player.place = MIDDLE + Vector2(60, 0)
	_run(rules, 3.0)
	_expect(rules.state == State.SETTLED and place == MIDDLE, "and then lets them come")
	_expect(rules.can_be_met(), "so they can meet")


func _test_warning() -> void:
	var rules := AggressiveBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(250, 0))
	player.facing = Vector2.LEFT
	_run(rules, 2 * STEP)
	_expect(rules.state == State.STALK and rules.opacity() < 0.5, "it follows, hard to see")
	var nearest := INF
	while rules.state == State.STALK:
		_run(rules, STEP)
		nearest = minf(nearest, place.distance_to(player.place))
	_expect(nearest > 150, "at a distance: %d" % nearest)
	_expect(place.x > player.place.x, "behind the player's back: %s" % place)
	_expect(rules.state == State.WARN and rules.opacity() == 1.0, "it warns in plain view")
	var stand := place
	var seconds := _run_until(rules, func() -> bool: return rules.state != State.WARN)
	_expect(seconds >= 1.0 and place == stand, "it stands and warns for %.2f s" % seconds)
	_expect(rules.state == State.CHARGE, "then it charges")

	rules = AggressiveBehavior.new(HOME, 1)
	_start(MIDDLE + Vector2(60, 0))
	_run(rules, 3 * STEP)
	_expect(rules.state == State.WARN, "a player who walks up to it is warned at once")
	_expect(_run_until(rules, func() -> bool: return rules.event == Event.ATTACKED) >= 1.0, "and has a second to leave")


func _test_charge() -> void:
	# Once it charges, running straight away is too late, but stepping aside helps.
	# [the player's velocity during the charge, whether it reaches them]
	for case: Array in [[Vector2.ZERO, true], [Vector2(220, 0), true], [Vector2(0, 220), false]]:
		var rules := AggressiveBehavior.new(Rect2(-900, -900, 3000, 3000), 1)
		_start(MIDDLE + Vector2(210, 0))
		while rules.state != State.CHARGE:
			_run(rules, STEP)
			place = MIDDLE
		var reached := false
		while rules.state == State.CHARGE:
			player.place += case[0] * STEP
			_run(rules, STEP)
			reached = reached or rules.event == Event.ATTACKED
		_expect(reached == case[1], "a player moving by %s is reached: %s" % [case[0], reached])
		_expect(rules.state == State.REST, "it rests afterwards")


func _test_hunt_ends() -> void:
	for state: CreatureBehavior.State in [State.STALK, State.WARN, State.CHARGE]:
		for reason in 2:
			var rules := AggressiveBehavior.new(HOME, 1)
			_start(MIDDLE + Vector2(200, 0))
			while rules.state != state:
				_run(rules, STEP)
			if reason == 0:
				player.may_be_attacked = false
			else:
				player.place = Vector2(HOME.end.x + 5, 300)
			_run(rules, STEP)
			_expect(rules.state == State.WANDER, "safe ground or leaving its home ends state %d" % state)


func _start(player_place: Vector2) -> void:
	place = MIDDLE
	player = CreatureBehavior.PlayerView.new()
	player.place = player_place


func _run(rules: CreatureBehavior, seconds: float) -> void:
	for step in maxi(1, roundi(seconds / STEP)):
		place += rules.step(STEP, place, player) * STEP
		place = place.clamp(rules.home.position, rules.home.end)


func _run_until(rules: CreatureBehavior, done: Callable) -> float:
	for step in 600:
		_run(rules, STEP)
		if done.call():
			return (step + 1) * STEP
	_expect(false, "it takes too long")
	return INF


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
