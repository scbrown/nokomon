extends WorldFeature
## The familiar has a habit since each decision, see FamiliarHabits. While the player rests
## near the place it goes there by itself, and it comes along when they walk on. Whoever needs
## the familiar meanwhile has it at once, see Familiar.stroll_to().

## The player rests when they have stood still for so long.
const REST_SECONDS := 3.0
## They walk on when they are so far from where they rested.
const WALKS_ON := 60.0
## At each end of a way it stops for a moment.
const STOP_SECONDS := 2.0

var _familiar: WorldFeature
var _habit: FamiliarHabits.Habit
## Which of its places it is at, or on its way to.
var _place := 0
var _stopped := 0.0
var _still := 0.0
var _rested_at := Vector2.ZERO


func setup() -> void:
	_familiar = world.get_node("Familiar")


func _physics_process(delta: float) -> void:
	var player := world.player
	if not player.input_enabled:
		return
	_still = _still + delta if player.velocity.is_zero_approx() else 0.0
	if _habit != null:
		_go_on(delta)
	elif _still >= REST_SECONDS and _familiar.is_free_for(self):
		_begin(FamiliarHabits.here(session.world_state, session.clock, player.position))


func _begin(habit: FamiliarHabits.Habit) -> void:
	_still = 0.0
	if habit == null:
		return
	_habit = habit
	_place = 0
	_stopped = 0.0
	_rested_at = world.player.position
	_go_on(0.0)


func _go_on(delta: float) -> void:
	var now := FamiliarHabits.here(session.world_state, session.clock, world.player.position)
	var walks_on := world.player.position.distance_to(_rested_at) > WALKS_ON
	if walks_on or now == null or now.id != _habit.id or not _familiar.stroll_to(self, _habit.places[_place], _habit.pose, _habit.line):
		_habit = null
		_still = 0.0
		_familiar.call_back(self)
		return
	if _habit.places.size() == 1 or not _familiar.is_there(self):
		return
	_stopped += delta
	if _stopped >= STOP_SECONDS:
		_stopped = 0.0
		_place = (_place + 1) % _habit.places.size()
