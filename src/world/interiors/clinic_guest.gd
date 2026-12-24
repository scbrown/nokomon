class_name ClinicGuest
extends VisibleCreature
## One of the player's friends at the clinic: lying in a nest, or walking about
## in the sanctuary with whatever it wears.

## World units that a guest may take, so that the owner's large sprites fit too.
const LONGEST := 150.0


## Short walks, and a moment for the player when greeted.
class Rules extends CreatureBehavior:
	const GREET_SECONDS := 1.5

	func greet() -> void:
		_enter(State.WAIT)

	func _act(delta: float, place: Vector2, _player: PlayerView) -> Vector2:
		if state != State.WAIT:
			return _wander(delta, place)
		if seconds > GREET_SECONDS:
			reset()
		return Vector2.ZERO


var friend: CreatureInstance


func _init(creature: CreatureInstance) -> void:
	friend = creature
	# It never notices the player by itself, so it starts no encounter.
	monitoring = false
	creature_name = friend.definition.species_name
	creature_texture = friend.definition.battle_texture
	cosmetics = friend.cosmetics.duplicate()
	var drawn := _used_rect().size * _pixel_scale()
	scale = Vector2.ONE / ceilf(maxi(drawn.x, drawn.y) / LONGEST)


func creature_id() -> StringName:
	return friend.definition.id


func feet() -> Vector2:
	return position + Vector2(0, GROUND * scale.y)


func stand_at(place: Vector2) -> void:
	position = place - Vector2(0, GROUND * scale.y)


func move_feet(to: Vector2, player_place: Vector2, delta: float) -> void:
	# The step is measured from full-size feet, so put those where these are.
	position = feet() - Vector2(0, GROUND)
	super(to, player_place, delta)
	stand_at(to)


## Turn to the player with a heart over its head.
func greet(player_place: Vector2) -> void:
	(behavior_rules as Rules).greet()
	move_feet(feet(), player_place, 0.01)
