extends WorldFeature
## The sanctuary beside the clinic, where Fernwood begins: a fenced piece of
## forest floor. Friends for whom the party has no room live here.

## The upper left corner, in world units.
const ORIGIN := Vector2(804, 580)
const FENCE := preload("res://assets/gen/town_fence.png")
const FENCE_STEP := 48
const COLUMNS := 6
## The way in is where these pieces of the lower fence are missing.
const GATE_COLUMNS: Array[int] = [2, 3]
const UPPER_FENCE := 72
const LOWER_FENCE := 264
const GATE := Vector2(144, LOWER_FENCE)
const REACH := 84.0
## Where friends stand, by their feet. There is room to see this many at once.
const PLACES: Array[Vector2] = [Vector2(60, 144), Vector2(222, 150), Vector2(60, 240), Vector2(234, 246), Vector2(144, 198)]
## World units that a friend may take, so that the owner's large sprites fit too.
const LONGEST := 150.0

var _friends: Array[VisibleCreature] = []


func setup() -> void:
	position = ORIGIN
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for column in COLUMNS:
		_add_fence(Vector2(column * FENCE_STEP, UPPER_FENCE))
		if not GATE_COLUMNS.has(column):
			_add_fence(Vector2(column * FENCE_STEP, LOWER_FENCE))
	session.friends_changed.connect(_show_friends)
	_show_friends()


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(position + GATE) > REACH:
		return false
	world.sanctuary_requested.emit()
	return true


func _show_friends() -> void:
	for friend in _friends:
		friend.queue_free()
	_friends.clear()
	for index in mini(session.sanctuary.size(), PLACES.size()):
		var creature := session.sanctuary[index]
		# Only to look at: it never notices the player, so it starts no encounter.
		var friend := VisibleCreature.new()
		friend.monitoring = false
		friend.creature_name = creature.definition.species_name
		friend.creature_texture = creature.definition.battle_texture
		friend.cosmetics = creature.cosmetics.duplicate()
		friend.scale = Vector2.ONE / ceilf(_longest_side(friend) / LONGEST)
		friend.position = PLACES[index] - Vector2(0, VisibleCreature.GROUND) * friend.scale
		add_child(friend)
		_friends.append(friend)


func _longest_side(friend: VisibleCreature) -> float:
	var drawn := friend.creature_texture.get_image().get_used_rect().size
	var pixel := friend.texture_rect().size.y / friend.creature_texture.get_height()
	return maxi(drawn.x, drawn.y) * pixel


## A piece of fence that stands on `foot`, its lower left corner.
func _add_fence(foot: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = FENCE
	sprite.centered = false
	sprite.offset = Vector2(0, -FENCE.get_height())
	sprite.position = foot
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	add_child(sprite)
