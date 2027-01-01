extends WorldFeature
## Whoever has just been won over is seen once more in the world: it comes to the player,
## stands beside them for a moment, and then goes along, or to the sanctuary when the party
## is full. After that it is out of sight, like everybody in the party. Nobody has to wait
## for it: it comes along at once with whoever walks on.

## How far away it may have been when it was won over.
const NEAR := 400.0
## Its feet stand so far beside the player's, or farther if it is large.
const BESIDE := 62.0
const ROOM := 24.0
const SPEED := 220.0
## Whoever is held up by something on its way comes no nearer after so long.
const COMING_SECONDS := 1.5
const STAY_SECONDS := 2.5
## The player has walked on.
const LEFT_BEHIND := 110.0
const LEAVING_SECONDS := 0.7
## Farther than one step: the player was put somewhere else, such as through a door.
const JUMP := 60.0

enum Stage { COMES, STAYS, LEAVES }

var _guest: ClinicGuest
var _stage := Stage.COMES
var _seconds := 0.0
var _in_party := true
## Where it stands, counted from the player.
var _beside := Vector2.ZERO
var _last_player := Vector2.INF


func setup() -> void:
	y_sort_enabled = true
	session.friend_joined.connect(_on_friend_joined)


## Nothing is shown of a friend who was not in the world, such as one from a test.
func _on_friend_joined(friend: CreatureInstance, in_party: bool) -> void:
	var found := _find(friend.definition.id)
	if found == null:
		return
	_end()
	_in_party = in_party
	_guest = ClinicGuest.new(friend)
	_guest.name = "Guest"
	_guest.behavior_rules = ClinicGuest.Rules.new(Rect2(), 0)
	_guest.stand_at(to_local(found.to_global(Vector2(0, VisibleCreature.GROUND))))
	add_child(_guest)
	_guest.move_feet(_guest.feet(), world.player.position, 0.0)
	# From now on this one is it.
	found.hide()
	_beside = _place_beside()
	_last_player = world.player.position
	_enter(Stage.COMES)


## The wild one that has become the friend.
func _find(species: StringName) -> VisibleCreature:
	var nearest: VisibleCreature
	var distance := NEAR
	for creature: VisibleCreature in get_tree().get_nodes_in_group(VisibleCreature.WILD):
		var away := creature.global_position.distance_to(world.player.position)
		if creature.creature_id() == species and creature.is_visible_in_tree() and away < distance:
			nearest = creature
			distance = away
	return nearest


## On the side where the familiar is not, unless there is no room. Then it stays where it is.
func _place_beside() -> Vector2:
	var at := world.player.position
	var familiar: Node2D = world.get_node("Familiar").companion
	var side := -1.0 if familiar.position.x > at.x else 1.0
	var away := maxf(BESIDE, _guest.body().size.x / 2 + ROOM)
	for step: float in [side, -side]:
		var place := Vector2(step * away, 0)
		if world.player.limit_step(at, at + place) == at + place:
			return place
	return _guest.feet() - at


func _enter(stage: Stage) -> void:
	_stage = stage
	_seconds = 0.0


func _physics_process(delta: float) -> void:
	if _guest == null:
		return
	var player := world.player
	if player.position.distance_to(_last_player) > JUMP:
		_end()
		return
	_last_player = player.position
	# It does not come while a battle is summed up, for nobody would see it.
	if not player.input_enabled and not dialogue.visible:
		return
	# In a talk time stands still for it, but it may come nearer.
	if player.input_enabled:
		_seconds += delta
	match _stage:
		Stage.COMES:
			_walk_to(player.position + _beside, delta)
			if _guest.feet() == player.position + _beside:
				_guest.greet(player.position)
				_enter(Stage.STAYS)
			elif _seconds >= COMING_SECONDS:
				_enter(Stage.LEAVES)
		Stage.STAYS:
			if _seconds >= STAY_SECONDS or _guest.feet().distance_to(player.position) > LEFT_BEHIND:
				_guest.behavior_rules.reset()
				_enter(Stage.LEAVES)
		Stage.LEAVES:
			# Along with the player, or ahead to the clinic.
			_walk_to(player.position if _in_party else ExplorationWorld.CLINIC_DOOR, delta)
			_guest.self_modulate.a = 1.0 - _seconds / LEAVING_SECONDS
			if _seconds >= LEAVING_SECONDS:
				_end()


func _walk_to(place: Vector2, delta: float) -> void:
	_guest.move_feet(_guest.feet().move_toward(place, SPEED * delta), world.player.position, delta)


func _end() -> void:
	if _guest != null:
		_guest.queue_free()
		_guest = null
