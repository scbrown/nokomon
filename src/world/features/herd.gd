extends WorldFeature
## The herd of the old path, seen from far away at dusk and at night. HerdWalk says where
## each of them is; this draws them. Nobody battles or befriends them: whoever comes too
## near sees them run, and they are back the next time round.

const MOST := 5
## In world units.
const SHY := 150.0
## Here the bank or the mill is in front of them, and hides the lights too.
const HIDDEN: Array[Rect2] = [Rect2(400, 372, 160, 76), Rect2(-60, 0, 260, 240)]

## Whoever has watched them for so long has seen it.
const WATCH_SECONDS := 2.0
const NEAR_SIGHT := 30.0
const SEEN: Dictionary[String, Array] = {
	PathDecision.UNDECIDED: [
		"Antlers come down the old path, one pair behind the other. Something glows in them, like lamps carried low.",
		"The first one lays its forehead against the bank and stands there. Then it turns, and all of them go back.",
	],
	PathDecision.THROUGH: [
		"They stopped in front of the arch, all of them. Then a small one walked through, and the others came after it.",
		"In the stubble they put their heads down and eat, as if they had done so every autumn.",
	],
	PathDecision.AROUND: [
		"They come down the path as far as the first cloth. The one in front looks past it for a long time.",
		"Then they turn west, toward the hill road. You count them, and there are fewer. The young one is not there.",
	],
	PathDecision.LANE: [
		"They come out of the arch one behind the other and go down the lane, close together. Nobody stops to eat.",
		"The last one looks across to the orchard, where the old trees were. Then it runs to catch up.",
	],
}

var _animals: Array[HerdAnimal] = []
## The time round in which they ran away, as day and round, or none.
var _ran := Vector2i(-1, -1)
var _run_seconds := 0.0
var _watched := 0.0


func setup() -> void:
	y_sort_enabled = true
	for index in MOST:
		var animal := HerdAnimal.new()
		animal.hides_lights = HIDDEN.map(func(area: Rect2) -> Rect2: return FarmsLayout.area(area))
		animal.name = "Animal%d" % index
		add_child(animal)
		_animals.append(animal)
	_show_all(0.0)


func _physics_process(delta: float) -> void:
	var is_here := ExplorationWorld.is_at_farms(world.player.position)
	visible = is_here and HerdWalk.is_time(session.clock)
	if not visible:
		_run_seconds = 0.0
		return
	_show_all(delta if world.player.input_enabled else 0.0)
	if world.player.input_enabled:
		_watch(delta)


func has_run() -> bool:
	return _ran == _now()


func _now() -> Vector2i:
	return Vector2i(session.clock.day, HerdWalk.round_of(session.clock))


func _show_all(delta: float) -> void:
	var goes := PathDecision.made(session.world_state)
	var who: Array = HerdWalk.WHO[goes]
	if has_run():
		_run(delta)
		return
	for index in _animals.size():
		var step := HerdWalk.step_of(index, goes, session.clock) if index < who.size() else HerdWalk.Step.new()
		_animals[index].show_step(step, FarmsLayout.at(step.place), index < who.size() and who[index], session.clock)
	var player := world.player.position
	if ExplorationWorld.is_at_farms(player) and _animals.any(func(animal: HerdAnimal) -> bool:
		return animal.visible and animal.position.distance_to(player) < SHY
	):
		_ran = _now()
		_run_seconds = 0.0


## Away from the player, along the way that they came or go.
func _run(delta: float) -> void:
	_run_seconds += delta
	for animal in _animals:
		if not animal.visible:
			continue
		var way := animal.position - world.player.position
		var is_on_path := FarmsLayout.is_in(animal.position, FarmsLayout.OLD_PATH)
		var direction := Vector2(0, 1.0 if way.y > 0.0 else -1.0) if is_on_path else Vector2(-1, 0)
		animal.run(direction, delta, _run_seconds)


func _watch(delta: float) -> void:
	var goes := PathDecision.made(session.world_state)
	var fact := PathDecision.HERD_SEEN if goes == PathDecision.UNDECIDED else PathDecision.HERD_SEEN_AGAIN
	if session.world_state.get_fact(fact) or has_run():
		return
	var first := _animals[0]
	var sight := FarmsLayout.at(HerdWalk.SIGHT[goes])
	var is_near_sight := first.visible and first.position.distance_to(sight) < NEAR_SIGHT * ExplorationWorld.PIXEL
	if not is_near_sight or not WorldArt.is_near_view(self, first.position, 0.0):
		return
	_watched += delta
	if _watched < WATCH_SECONDS:
		return
	_watched = 0.0
	# Before the words, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(fact, true)
	session.save()
	dialogue.say("", SEEN[goes])
